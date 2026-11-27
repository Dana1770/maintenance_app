# -- coding: utf-8 --
from datetime import datetime, timezone
import logging
import math
import re as _re

from odoo import fields, http
from odoo.http import request

_logger = logging.getLogger(__name__)

EARTH_RADIUS_M = 6_371_000


def _utc_now_str():
    return datetime.now(timezone.utc).strftime('%Y-%m-%d %H:%M:%S')


def _utc_now_str_precise():
    return datetime.now(timezone.utc).strftime('%Y-%m-%dT%H:%M:%S.%f') + 'Z'


def _utc_now_dt():
    return datetime.now(timezone.utc).replace(tzinfo=None)


def _seconds_to_hours(seconds):
    return float(seconds) / 3600.0


def _haversine_distance(lat1, lng1, lat2, lng2):
    phi1, phi2 = math.radians(lat1), math.radians(lat2)
    dphi = math.radians(lat2 - lat1)
    dlam = math.radians(lng2 - lng1)
    a = (math.sin(dphi / 2) ** 2
         + math.cos(phi1) * math.cos(phi2) * math.sin(dlam / 2) ** 2)
    return EARTH_RADIUS_M * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))


_URL_COORD_PATTERNS = [
    r'[?&]q=(-?[\d.]+),(-?[\d.]+)',
    r'[?&]ll=(-?[\d.]+),(-?[\d.]+)',
    r'/@(-?[\d.]+),(-?[\d.]+)',
    r'[?&]center=(-?[\d.]+),(-?[\d.]+)',
    r'maps/place/[^/]*/(-?[\d.]+),(-?[\d.]+)',
    r'!3d(-?[\d.]+)!4d(-?[\d.]+)',
    r'maps\?q=(-?[\d.]+)%2C(-?[\d.]+)',
]


def _extract_coords_from_url(url):
    if not url:
        return None
    for pat in _URL_COORD_PATTERNS:
        m = _re.search(pat, url)
        if m:
            try:
                lat = float(m.group(1))
                lng = float(m.group(2))
                if abs(lat) > 0.0001 and abs(lng) > 0.0001:
                    return lat, lng
            except (ValueError, TypeError):
                pass
    return None


def _is_portal_user():
    user = request.env['res.users'].sudo().browse(request.env.uid)
    return bool(user.share)


def _check_task_access(task_id):
    uid  = request.env.uid
    task = request.env['project.task'].sudo().browse(int(task_id))
    if not task.exists():
        return None, {'success': False, 'error': 'task not found'}
    if uid in task.user_ids.ids:
        return task, None
    user = request.env['res.users'].sudo().browse(uid)
    if not user.share:
        return task, None
    if task.partner_id and user.partner_id \
            and task.partner_id.id == user.partner_id.id:
        return task, None
    employee = request.env['hr.employee'].sudo().search(
        [('user_id', '=', uid)], limit=1
    )
    if employee:
        return task, None
    return None, {'success': False, 'error': 'access denied'}


def _get_employee_id(uid, auto_create=True):
    emp = request.env['hr.employee'].sudo().search(
        [('user_id', '=', uid)], limit=1
    )
    if emp:
        return emp.id
    if not auto_create:
        return None
    # No employee linked to this user yet — derive one from res.users so
    # timesheet creation never fails just because nobody set this up in
    # the backend manually.
    try:
        user = request.env['res.users'].sudo().browse(uid)
        if not user.exists() or user.share:
            return None
        new_emp = request.env['hr.employee'].sudo().create({
            'name': user.name or user.login,
            'user_id': user.id,
            'work_email': user.email or False,
            'company_id': user.company_id.id if user.company_id else False,
            'active': True,
        })
        _logger.info('[FSM] _get_employee_id: auto-created employee %d for user %d (%s)',
                     new_emp.id, uid, user.name)
        return new_emp.id
    except Exception as exc:
        _logger.warning('[FSM] _get_employee_id: auto-create failed for uid=%s: %s', uid, exc)
        return None


def _resolve_partner_coords(partner):
    try:
        lat = float(partner.sudo().partner_latitude or 0)
        lng = float(partner.sudo().partner_longitude or 0)
        if abs(lat) > 0.0001 and abs(lng) > 0.0001:
            return lat, lng
    except (TypeError, ValueError):
        pass
    for link_field in ('google_map_link_manual', 'google_map_link'):
        try:
            link = (getattr(partner.sudo(), link_field, None) or '').strip()
        except Exception:
            link = ''
        if link:
            coords = _extract_coords_from_url(link)
            if coords:
                _logger.info('[FSM] _resolve_partner_coords: extracted from %s -> %s',
                             link_field, coords)
                return coords
    return 0.0, 0.0


def _check_geofence(task, user_lat, user_lng):
    partner = task.sudo().partner_id
    if not partner:
        return True, None, 0
    restriction_m = int(partner.sudo().restriction_m or 0)
    if restriction_m <= 0:
        return True, None, 0
    p_lat, p_lng = _resolve_partner_coords(partner)
    has_partner_coords = abs(p_lat) > 0.0001 and abs(p_lng) > 0.0001
    if not has_partner_coords:
        return False, None, restriction_m
    if user_lat is None or user_lng is None:
        return False, None, restriction_m
    distance_m = _haversine_distance(float(user_lat), float(user_lng), p_lat, p_lng)
    ok = distance_m <= restriction_m
    return ok, distance_m, restriction_m


def _check_partner_location(task):
    partner = task.sudo().partner_id
    if not partner:
        return False
    if (partner.sudo().google_map_link_manual or '').strip():
        return True
    try:
        lat = float(partner.sudo().partner_latitude or 0)
        lng = float(partner.sudo().partner_longitude or 0)
        if abs(lat) > 0.0001 and abs(lng) > 0.0001:
            return True
    except (TypeError, ValueError):
        pass
    return False


def _complete_worksheet(task, model, values, existing_record_id=None):
    """
    Save the worksheet for this task as part of /fsm/task/complete.

    Strategy:
      1. If existing_record_id is supplied → update that record.
      2. Else if a record already exists for this task → update it.
      3. Only create a brand-new record when none exists yet.

    This guarantees exactly one worksheet record per task completion cycle,
    whether the technician saved mid-form (via /fsm/worksheet/save) or not.
    Any boolean field not sent by the app defaults to True.
    """
    env = request.env
    try:
        Model = env[model].sudo()
    except Exception as exc:
        return {'action': None, 'error': f'unknown model {model}: {exc}'}

    vals = dict(values or {})
    try:
        all_fields = Model.fields_get(attributes=['type'])
        for fname, fdef in all_fields.items():
            if fdef.get('type') == 'boolean' and fname not in vals:
                vals[fname] = True
    except Exception as exc:
        _logger.warning('[FSM] _complete_worksheet: fields_get failed: %s', exc)

    try:
        # 1. Use the record the app already knows about
        if existing_record_id:
            rec = Model.browse(int(existing_record_id))
            if rec.exists():
                rec.write(vals)
                request.env.cr.commit()
                return {'action': 'updated', 'record_id': rec.id}

        # 2. Find any existing record for this task (created by /fsm/worksheet/save)
        existing = Model.search([('x_project_task_id', '=', task.id)], limit=1)
        if existing:
            existing.write(vals)
            request.env.cr.commit()
            return {'action': 'updated', 'record_id': existing.id}

        # 3. No record at all → create one now
        vals['x_project_task_id'] = task.id
        new_rec = Model.create(vals)
        request.env.cr.commit()
        return {'action': 'created', 'record_id': new_rec.id}
    except Exception as exc:
        _logger.warning('[FSM] _complete_worksheet: save failed: %s', exc)
        return {'action': None, 'error': str(exc)}


def _is_task_done(task):
    return bool(task.sudo().fs_mobile_last_complete)


def _create_timesheet(task, duration, description='Maintenance visit', unit='hours', uid=None):
    """
    Create an analytic timesheet line for the task.

    Accepts duration in seconds (unit='seconds') or hours (unit='hours').
    Minimum recorded time: 1 second (0.000278 h).  Zero-duration calls are
    silently skipped and return None.
    """
    if uid is None:
        uid = request.env.uid
    employee_id = _get_employee_id(uid, auto_create=True)
    if not employee_id:
        for u in task.sudo().user_ids:
            if not u.share:
                employee_id = _get_employee_id(u.id, auto_create=False)
                if employee_id:
                    break

    # ── Convert to hours ──────────────────────────────────────────────────────
    if unit == 'seconds':
        hours = float(duration) / 3600.0
    else:
        hours = float(duration)

    # Skip if truly zero — but accept any positive value (even 1 second = 0.000278 h)
    if hours <= 0:
        _logger.info('[FSM] _create_timesheet: skipping zero duration for task %d', task.id)
        return None

    # Round to nearest second so Odoo doesn't store floating noise
    hours = round(hours, 6)

    today = datetime.now().date()
    vals  = {
        'task_id':     task.id,
        'name':        description,
        'unit_amount': hours,
        'date':        today,
    }
    if task.project_id:
        vals['project_id'] = task.project_id.id
    if employee_id:
        vals['employee_id'] = employee_id

    _logger.info(
        '[FSM] _create_timesheet: task=%d  %.1f secs → %.6f hours  employee=%s',
        task.id, float(duration) if unit == 'seconds' else hours * 3600,
        hours, employee_id
    )

    try:
        line = request.env['account.analytic.line'].sudo().create(vals)
        return line.id
    except Exception as exc:
        _logger.warning('[FSM] timesheet create error: %s', exc)
        return None


def _find_done_stage(task):
    project_ids   = [task.project_id.id] if task.project_id else []
    done_keywords = ['done', 'complet', 'finish', 'close', 'تنفيذ', 'منجز']
    StageModel    = request.env['project.task.type'].sudo()
    for kw in done_keywords:
        domain = [('name', 'ilike', kw)]
        if project_ids:
            domain = [('project_ids', 'in', project_ids)] + domain
        stage = StageModel.search(domain, limit=1)
        if stage:
            return stage.id
    for kw in done_keywords:
        stage = StageModel.search([('name', 'ilike', kw)], limit=1)
        if stage:
            return stage.id
    if project_ids:
        stage = StageModel.search([('project_ids', 'in', project_ids)],
                                  order='sequence desc', limit=1)
        if stage:
            return stage.id
    stage = StageModel.search([], order='sequence desc', limit=1)
    return stage.id if stage else None


def _get_or_create_timer_record(task, uid):
    TimerModel = request.env['timer.timer'].sudo()
    timer = TimerModel.search([
        ('res_model', '=', 'project.task'),
        ('res_id',    '=', task.id),
        ('user_id',   '=', uid),
    ], limit=1)
    if not timer:
        timer = TimerModel.create({
            'res_model': 'project.task',
            'res_id':    task.id,
            'user_id':   uid,
        })
    return timer


def _get_timer_state(task, uid):
    try:
        TimerModel = request.env['timer.timer'].sudo()
        timer = TimerModel.search([
            ('res_model', '=', 'project.task'),
            ('res_id',    '=', task.id),
            ('user_id',   '=', uid),
        ], limit=1)
        if not timer or not timer.timer_start:
            return {'is_running': False, 'is_paused': False,
                    'timer_start': None, 'timer_pause': None, 'has_timer': False}
        if not timer.timer_pause:
            return {'is_running': True, 'is_paused': False,
                    'timer_start': timer.timer_start, 'timer_pause': None, 'has_timer': True}
        return {'is_running': False, 'is_paused': True,
                'timer_start': timer.timer_start, 'timer_pause': timer.timer_pause,
                'has_timer': True}
    except Exception as exc:
        _logger.error('[FSM] Error getting timer state: %s', exc)
        return {'is_running': False, 'is_paused': False,
                'timer_start': None, 'timer_pause': None, 'has_timer': False, 'error': str(exc)}


def _get_current_session_seconds(task, uid):
    try:
        TimerModel = request.env['timer.timer'].sudo()
        timer = TimerModel.search([
            ('res_model', '=', 'project.task'),
            ('res_id',    '=', task.id),
            ('user_id',   '=', uid),
        ], limit=1)
        if not timer or not timer.timer_start:
            return 0
        if timer.timer_pause:
            elapsed = (timer.timer_pause - timer.timer_start).total_seconds()
        else:
            elapsed = (_utc_now_dt() - timer.timer_start).total_seconds()
        return max(0, elapsed)
    except Exception as exc:
        _logger.error('[FSM] Error calculating elapsed time: %s', exc)
        return 0


def _timer_start_portal(task, uid):
    try:
        TimerModel = request.env['timer.timer'].sudo()
        timer = TimerModel.search([
            ('res_model', '=', 'project.task'),
            ('res_id',    '=', task.id),
            ('user_id',   '=', uid),
        ], limit=1)
        now = fields.Datetime.now()
        if timer:
            timer.write({'timer_start': now, 'timer_pause': False})
        else:
            timer = TimerModel.create({
                'res_model': 'project.task', 'res_id': task.id,
                'user_id': uid, 'timer_start': now, 'timer_pause': False,
            })
        request.env.cr.commit()
        return now
    except Exception as exc:
        _logger.error('[FSM] Error starting portal timer: %s', exc)
        raise


def _timer_pause_portal(task, uid):
    try:
        TimerModel = request.env['timer.timer'].sudo()
        timer = TimerModel.search([
            ('res_model', '=', 'project.task'),
            ('res_id',    '=', task.id),
            ('user_id',   '=', uid),
        ], limit=1)
        now = None
        if timer and timer.timer_start and not timer.timer_pause:
            now = fields.Datetime.now()
            timer.write({'timer_pause': now})
        request.env.cr.commit()
        return now
    except Exception as exc:
        _logger.error('[FSM] Error pausing portal timer: %s', exc)
        raise


def _timer_resume_portal(task, uid):
    try:
        TimerModel = request.env['timer.timer'].sudo()
        timer = TimerModel.search([
            ('res_model', '=', 'project.task'),
            ('res_id',    '=', task.id),
            ('user_id',   '=', uid),
        ], limit=1)
        now = fields.Datetime.now()
        if timer and timer.timer_start and timer.timer_pause:
            new_start = timer.timer_start + (now - timer.timer_pause)
            timer.write({'timer_start': new_start, 'timer_pause': False})
            request.env.cr.commit()
            return new_start
        if not timer or not timer.timer_start:
            return _timer_start_portal(task, uid)
        request.env.cr.commit()
        return timer.timer_start
    except Exception as exc:
        _logger.error('[FSM] Error resuming portal timer: %s', exc)
        raise


def _timer_stop_portal(task, uid):
    try:
        TimerModel = request.env['timer.timer'].sudo()
        timer = TimerModel.search([
            ('res_model', '=', 'project.task'),
            ('res_id',    '=', task.id),
            ('user_id',   '=', uid),
        ], limit=1)
        seconds_spent = 0.0
        if timer and timer.timer_start:
            now = fields.Datetime.now()
            if timer.timer_pause:
                seconds_spent = (timer.timer_pause - timer.timer_start).total_seconds()
            else:
                seconds_spent = (now - timer.timer_start).total_seconds()
            timer.write({'timer_start': False, 'timer_pause': False})
        request.env.cr.commit()
        return max(0.0, seconds_spent)
    except Exception as exc:
        _logger.error('[FSM] Error stopping portal timer: %s', exc)
        raise


def _sync_internal_user_timer(task, method_name, timer_start_dt=None):
    try:
        internal_user = None
        for u in task.sudo().user_ids:
            if not u.share:
                internal_user = u
                break
        if not internal_user:
            fallback_uid = int(
                request.env['ir.config_parameter'].sudo()
                .get_param('fsm_app.sync_timer_fallback_uid', default='2')
            )
            internal_user = request.env['res.users'].sudo().browse(fallback_uid)
            if not internal_user.exists() or internal_user.share:
                return
        TimerModel = request.env['timer.timer'].sudo()
        timer = TimerModel.search([
            ('res_model', '=', 'project.task'),
            ('res_id',    '=', task.id),
            ('user_id',   '=', internal_user.id),
        ], limit=1)
        if method_name == 'start':
            ts = timer_start_dt or fields.Datetime.now()
            if timer:
                timer.write({'timer_start': ts, 'timer_pause': False})
            else:
                TimerModel.create({'res_model': 'project.task', 'res_id': task.id,
                                   'user_id': internal_user.id, 'timer_start': ts,
                                   'timer_pause': False})
            task.sudo().write({'timer_start': ts})
        elif method_name == 'pause':
            now = fields.Datetime.now()
            if timer and timer.timer_start:
                timer.write({'timer_pause': now})
            task.sudo().write({'timer_start': False})
        elif method_name == 'resume':
            ts = timer_start_dt or fields.Datetime.now()
            if timer:
                timer.write({'timer_start': ts, 'timer_pause': False})
            else:
                TimerModel.create({'res_model': 'project.task', 'res_id': task.id,
                                   'user_id': internal_user.id, 'timer_start': ts,
                                   'timer_pause': False})
            task.sudo().write({'timer_start': ts})
        elif method_name == 'stop':
            if timer:
                timer.write({'timer_start': False, 'timer_pause': False})
            task.sudo().write({'timer_start': False})
        request.env.cr.commit()
    except Exception as exc:
        _logger.warning('[FSM] sync_timer: %s failed (non-fatal) task=%s: %s',
                        method_name, task.id, exc)


def _build_maps_url(lat, lng):
    try:
        flat = float(lat or 0)
        flng = float(lng or 0)
        if abs(flat) > 0.0001 and abs(flng) > 0.0001:
            return f'https://www.google.com/maps?q={flat},{flng}'
    except (TypeError, ValueError):
        pass
    return None


def _partner_to_dict(p):
    """Serialize a res.partner record to a dict including phone/mobile."""
    manual_link = (p.google_map_link_manual or '').strip() or None
    if not manual_link:
        manual_link = _build_maps_url(p.partner_latitude, p.partner_longitude)
    return {
        'id':                     p.id,
        'name':                   p.name or '',
        'phone':                  p.phone or False,
        'mobile':                 p.mobile or False,
        'email':                  p.email or False,
        'street':                 p.street or '',
        'city':                   p.city or '',
        'partner_latitude':       float(p.partner_latitude or 0) or False,
        'partner_longitude':      float(p.partner_longitude or 0) or False,
        'google_map_link_manual': manual_link or False,
        'google_map_link':        False,
        'image_128':              False,
    }


class FSMTaskController(http.Controller):

    def _task_to_dict(self, t):
        type_val    = None
        manual_link = None
        if t.fs_task_type_id:
            type_val = [t.fs_task_type_id.id, t.fs_task_type_id.name]
        if t.partner_id:
            manual_link = (t.partner_id.google_map_link_manual or '').strip() or None
            if not manual_link:
                manual_link = _build_maps_url(
                    t.partner_id.partner_latitude,
                    t.partner_id.partner_longitude,
                ) or None
        return {
            'id':                       t.id,
            'name':                     t.name,
            'stage_id':                 [t.stage_id.id, t.stage_id.name] if t.stage_id else None,
            'project_id':               [t.project_id.id, t.project_id.name] if t.project_id else None,
            'partner_id':               [t.partner_id.id, t.partner_id.name] if t.partner_id else None,
            'user_ids':                 t.user_ids.ids,
            'date_deadline':            str(t.date_deadline) if t.date_deadline else None,
            'priority':                 t.priority,
            'description':              t.description or None,
            'fs_task_type_id':          type_val,
            'planned_date_begin':       str(t.planned_date_begin) if t.planned_date_begin else None,
            'active':                   t.active,
            'google_map_link_manual':   manual_link,
            # ── Recurrence fields (used by app to hide/show after completion) ──
            'repeat_interval':          int(t.repeat_interval) if t.repeat_interval else 0,
            'repeat_unit':              t.repeat_unit or None,
            'date_last_stage_update':   str(t.date_last_stage_update) if t.date_last_stage_update else None,
            'is_closed':                bool(t.stage_id.closed) if t.stage_id and hasattr(t.stage_id, 'closed') else False,
            'contract_number':               t.contract_number or False,
            'contract_number_new':           t.contract_number_new or False,
            # 'supply_installation_elevator':  t.supply_installation_elevator or False,
        }

    def _ensure_sale_order(self, task):
        so = task.sudo().sale_order_id
        if so:
            return so
        try:
            task.sudo()._fsm_ensure_sale_order()
            return task.sudo().sale_order_id
        except Exception:
            pass
        try:
            so = request.env['sale.order'].sudo().create({
                'partner_id': task.partner_id.id,
                'company_id': task.company_id.id if task.company_id else False,
            })
            task.sudo().write({'sale_order_id': so.id})
            return so
        except Exception:
            return False

    # ── NEW: /fsm/partners ────────────────────────────────────────────────────
    @http.route('/fsm/partners', type='json', auth='user', methods=['POST'], csrf=False)
    def get_partners(self, partner_ids=None, **kwargs):
        """
        Return partner records including phone and mobile.
        Called by the mobile app to fetch customer contact details.
        """
        if not partner_ids:
            return {'partners': [], 'count': 0}
        try:
            partners = request.env['res.partner'].sudo().browse(
                [int(i) for i in partner_ids]
            ).filtered('active')
            result = [_partner_to_dict(p) for p in partners]
            _logger.info('[FSM] /fsm/partners: returning %d partners', len(result))
            return {'partners': result, 'count': len(result)}
        except Exception as exc:
            _logger.error('[FSM] /fsm/partners error: %s', exc)
            return {'partners': [], 'error': str(exc)}

    @http.route('/fsm/my_tasks', type='json', auth='user', methods=['POST'], csrf=False)
    def get_my_tasks(self, **kwargs):
        """
        Return tasks for the current user, applying recurrence visibility logic.

        A task with planned_date_begin + repeat_interval + repeat_unit is treated
        as a recurring maintenance task:

          - Not yet done  → always show (still pending)
          - Just completed → hide immediately
          - Completed and next_due <= now → show again (due for next visit)
          - Completed and next_due >  now → hide (still in cooldown period)

        next_due = date_last_stage_update + (repeat_interval * repeat_unit days)

        Tasks without repeat_interval or planned_date_begin are shown normally.
        On any error processing a task it is shown (safe default, never silently dropped).
        """
        from datetime import timedelta

        uid = request.env.uid
        now = datetime.utcnow()

        tasks = request.env['project.task'].sudo().search([
            ('active',   '=', True),
            ('user_ids', 'in', [uid]),
            ('stage_id.name', '!=', 'Expired'),
        ], order='priority desc, date_deadline asc', limit=500)

        _DONE_KWS  = ('done', 'complet', 'finish', 'close', 'تنفيذ', 'منجز')
        _UNIT_DAYS = {'day': 1, 'week': 7, 'month': 30, 'year': 365}

        visible = []
        for t in tasks:
            try:
                from dateutil.relativedelta import relativedelta

                # ── 1. Is the task done (completed from mobile)? ──────────────
                last_complete = getattr(t, 'fs_mobile_last_complete', None)
                stage         = t.stage_id
                is_done       = bool(last_complete) or bool(getattr(stage, 'closed', False))

                # Normalise last_complete to datetime
                if last_complete and isinstance(last_complete, str):
                    last_complete = datetime.strptime(last_complete[:19], '%Y-%m-%d %H:%M:%S')

                # Not done yet → always show, no further checks needed
                if not is_done:
                    visible.append(self._task_to_dict(t))
                    continue

                # ── 2. Task IS done — apply recurrence to decide if it's time ─
                planned_start   = getattr(t, 'planned_date_begin', None)
                visit_every     = int(getattr(t, 'visit_every',     0) or 0)
                month_count     = int(getattr(t, 'month_count',     0) or 0)
                repeat_interval = int(getattr(t, 'repeat_interval', 0) or 0)
                repeat_unit     = (getattr(t, 'repeat_unit', '') or '').lower().strip()

                # No planned date → completed + no schedule = hide permanently
                if not planned_start:
                    _logger.info('[FSM] HIDE done task "%s" (id=%d): no planned_date_begin', t.name, t.id)
                    continue

                if isinstance(planned_start, str):
                    planned_start = datetime.strptime(planned_start[:19], '%Y-%m-%d %H:%M:%S')

                # Interval in months (alqased_custom preferred, Odoo repeat fallback)
                if visit_every > 0:
                    interval_months = visit_every
                elif repeat_interval > 0 and repeat_unit == 'month':
                    interval_months = repeat_interval
                else:
                    # No recurrence → hide permanently after completion
                    _logger.info('[FSM] HIDE done task "%s" (id=%d): no recurrence interval', t.name, t.id)
                    continue

                # End date: date_deadline is primary. month_count = number of visits
                # (Visits Count), NOT months duration — only used as fallback.
                end_dt = None
                raw_end = getattr(t, 'date_deadline', None)
                if raw_end:
                    if isinstance(raw_end, str):
                        end_dt = datetime.strptime(raw_end[:19], '%Y-%m-%d %H:%M:%S')
                    elif not isinstance(raw_end, datetime):
                        end_dt = datetime.combine(raw_end, datetime.min.time())
                    else:
                        end_dt = raw_end
                elif month_count > 0:
                    end_dt = planned_start + relativedelta(months=month_count * interval_months)

                # Past end → hide forever
                if end_dt and now > end_dt:
                    _logger.info('[FSM] HIDE "%s" (id=%d): past end date %s', t.name, t.id, end_dt.date())
                    continue

                # ── 3. Find which window we're in ────────────────────────────
                # Occurrences: planned, planned+1*interval, planned+2*interval ...
                # "Window N" = [planned + N*interval, planned + (N+1)*interval)
                # We find the window that contains 'now'.
                n = 0
                while planned_start + relativedelta(months=interval_months * (n + 1)) <= now:
                    n += 1
                # Window N: starts at window_start, ends at next_due
                window_start = planned_start + relativedelta(months=interval_months * n)
                next_due     = planned_start + relativedelta(months=interval_months * (n + 1))

                # If next_due is past end, this is the last window — still valid
                if end_dt and next_due > end_dt:
                    next_due = end_dt

                # Task was completed in THIS window (after window_start) → hide
                if last_complete and last_complete >= window_start:
                    _logger.info(
                        '[FSM] HIDE "%s" (id=%d): completed %s in window [%s, %s)',
                        t.name, t.id, last_complete.date(), window_start.date(), next_due.date()
                    )
                    continue

                # Completed in a previous window (or never in this window) → show
                _logger.info(
                    '[FSM] SHOW "%s" (id=%d): window since %s, next_due %s',
                    t.name, t.id, window_start.date(), next_due.date()
                )
                visible.append(self._task_to_dict(t))

            except Exception as exc:
                _logger.warning(
                    '[FSM] get_my_tasks: error on task id=%s, showing it. err=%s',
                    getattr(t, 'id', '?'), exc
                )
                visible.append(self._task_to_dict(t))

        return {'tasks': visible, 'count': len(visible)}

    @http.route('/fsm/tasks_for_partner', type='json', auth='user', methods=['POST'], csrf=False)
    def get_tasks_for_partner(self, partner_id=None, **kwargs):
        if not partner_id:
            return {'tasks': [], 'count': 0}
        uid   = request.env.uid
        tasks = request.env['project.task'].sudo().search([
            ('active',     '=', True),
            ('partner_id', '=', int(partner_id)),
            ('user_ids',   'in', [uid]),
            ('stage_id.name', '!=', 'Expired'),
        ], order='date_deadline desc', limit=100)
        return {'tasks': [self._task_to_dict(t) for t in tasks], 'count': len(tasks)}

    @http.route('/fsm/products', type='json', auth='user', methods=['POST'], csrf=False)
    def get_products(self, limit=2000, **kwargs):
        products = request.env['product.product'].sudo().search([
            ('sale_ok', '=', True),
            ('type', 'in', ['product', 'consu']),
        ], limit=int(limit))
        result = []
        for p in products:
            categ = [p.categ_id.id, p.categ_id.name] if p.categ_id else False
            img   = False
            try:
                img = p.image_128.decode('utf-8') if p.image_128 else False
            except Exception:
                img = False
            result.append({
                'id': p.id, 'name': p.name,
                'default_code': p.default_code or '',
                'list_price': p.list_price or 0,
                'qty_available': p.qty_available or 0,
                'categ_id': categ, 'image_128': img, 'type': p.type,
            })
        return {'products': result, 'count': len(result)}

    @http.route('/fsm/worksheet', type='json', auth='user', methods=['POST'], csrf=False)
    def get_worksheet(self, task_id=None, **kwargs):
        if not task_id:
            return {'error': 'task_id required'}
        env     = request.env
        task_id = int(task_id)
        uid     = env.uid
        task    = env['project.task'].sudo().browse(task_id)
        if not task.exists():
            return {'error': 'task not found'}
        user = env['res.users'].sudo().browse(uid)
        has_access = (
            uid in task.user_ids.ids
            or (task.partner_id and user.partner_id
                and task.partner_id.id == user.partner_id.id)
            or not user.share
            or env['hr.employee'].sudo().search([('user_id', '=', uid)], limit=1)
        )
        if not has_access:
            return {'error': 'access denied'}
        tmpl = task.sudo().worksheet_template_id
        if not tmpl:
            return {'error': 'no worksheet_template_id on task'}
        model_id = tmpl.sudo().model_id
        if not model_id:
            return {'error': 'worksheet.template has no model_id'}
        worksheet_model = model_id.sudo().model
        if not worksheet_model:
            return {'error': 'ir.model has no model name'}
        SKIP_TYPES = {'many2many', 'one2many', 'binary', 'reference', 'many2one'}
        SKIP_NAMES = {
            'x_project_task_id', 'x_name', 'id', 'display_name',
            '__last_update', 'create_uid', 'write_uid', 'create_date', 'write_date',
        }
        try:
            all_fields = env[worksheet_model].sudo().fields_get(
                attributes=['type', 'string', 'selection', 'required', 'readonly']
            )
        except Exception as exc:
            return {'error': f'fields_get failed: {exc}'}
        visible_fields = {}
        for fname, fdef in all_fields.items():
            if fname in SKIP_NAMES or fdef.get('type') in SKIP_TYPES:
                continue
            if not fname.startswith('x_'):
                continue
            if fdef.get('type') == 'selection':
                sel = fdef.get('selection', [])
                if callable(sel):
                    try:
                        sel = sel()
                    except Exception:
                        sel = []
                fdef['selection'] = [[k, v] for k, v in sel]
            visible_fields[fname] = fdef
        if not visible_fields:
            return {'error': 'no x_ fields on worksheet model'}
        record = None
        try:
            ws_records = env[worksheet_model].sudo().search(
                [('x_project_task_id', '=', task_id)], limit=1
            )
            if ws_records:
                ws     = ws_records[0]
                record = {'id': ws.id}
                for fname in visible_fields:
                    val = getattr(ws, fname, False)
                    if hasattr(val, 'id'):
                        val = val.id or False
                    elif val is None:
                        val = False
                    record[fname] = val
        except Exception:
            record = None
        return {
            'model': worksheet_model, 'task_field': 'x_project_task_id',
            'fields': visible_fields, 'record': record,
        }

    @http.route('/fsm/worksheet/save', type='json', auth='user', methods=['POST'], csrf=False)
    def save_worksheet(self, task_id=None, model=None, values=None,
                       existing_record_id=None, **kwargs):
        if not task_id or not model or not values:
            return {'success': False, 'error': 'missing params'}
        task_id = int(task_id)
        env     = request.env
        task    = env['project.task'].sudo().browse(task_id)
        if not task.exists():
            return {'success': False, 'error': 'task not found'}
        uid  = env.uid
        user = env['res.users'].sudo().browse(uid)
        has_access = (
            uid in task.user_ids.ids
            or (task.partner_id and user.partner_id
                and task.partner_id.id == user.partner_id.id)
            or not user.share
            or env['hr.employee'].sudo().search([('user_id', '=', uid)], limit=1)
        )
        if not has_access:
            return {'success': False, 'error': 'access denied'}
        try:
            # ── Try existing_record_id first ──────────────────────────────────
            if existing_record_id:
                rec = env[model].sudo().browse(int(existing_record_id))
                if rec.exists():
                    rec.write(values)
                    return {'success': True, 'record_id': rec.id}

            # ── Look up existing record for this task ─────────────────────────
            existing = env[model].sudo().search(
                [('x_project_task_id', '=', task_id)], limit=1
            )
            if existing:
                existing.write(values)
                return {'success': True, 'record_id': existing.id}

            # ── No record exists yet → create it (first save only) ────────────
            values['x_project_task_id'] = task_id
            new_rec = env[model].sudo().create(values)
            request.env.cr.commit()
            _logger.info('[FSM] save_worksheet: created new record id=%d for task=%d',
                         new_rec.id, task_id)
            return {'success': True, 'record_id': new_rec.id}

        except Exception as exc:
            return {'success': False, 'error': str(exc)}

    @http.route('/fsm/materials', type='json', auth='user', methods=['POST'], csrf=False)
    def get_materials(self, task_id=None, **kwargs):
        if not task_id:
            return {'materials': [], 'error': 'task_id required'}
        task, err = _check_task_access(task_id)
        if err:
            return {'materials': [], **err}
        result = []
        try:
            so = task.sudo().sale_order_id
            if not so:
                return {'materials': [], 'count': 0}
            lines = request.env['sale.order.line'].sudo().search([
                ('order_id',        '=', so.id),
                ('task_id',         '=', int(task_id)),
                ('product_id',      '!=', False),
                ('product_uom_qty', '>',  0),
            ])
            for line in lines:
                prod = line.product_id
                result.append({
                    'id':              line.id,
                    'product_id':      [prod.id, prod.name],
                    'product_uom_qty': line.product_uom_qty,
                    'name':            prod.name,
                    'default_code':    prod.default_code or '',
                    'list_price':      line.price_unit or prod.list_price or 0,
                    'image_128':       False,
                })
        except Exception as exc:
            return {'materials': [], 'error': str(exc)}
        return {'materials': result, 'count': len(result)}

    @http.route('/fsm/materials/add', type='json', auth='user', methods=['POST'], csrf=False)
    def add_materials(self, task_id=None, items=None, **kwargs):
        if not task_id or not items:
            return {'results': [], 'error': 'task_id and items required'}
        task, err = _check_task_access(task_id)
        if err:
            return {'results': [], **err}
        so = self._ensure_sale_order(task)
        if not so:
            return {'results': [], 'error': 'could not find or create sale order for task'}
        results = []
        for item in items:
            product_id = item.get('product_id')
            qty        = float(item.get('qty', 1))
            if not product_id:
                results.append({'product_id': None, 'qty': qty,
                                'success': False, 'error': 'no product_id'})
                continue
            try:
                product_id = int(product_id)
                existing   = request.env['sale.order.line'].sudo().search([
                    ('order_id',   '=', so.id),
                    ('task_id',    '=', int(task_id)),
                    ('product_id', '=', product_id),
                ], limit=1)
                if existing:
                    existing.write({'product_uom_qty': existing.product_uom_qty + qty})
                    results.append({'product_id': product_id, 'qty': qty,
                                    'success': True, 'record_id': existing.id, 'action': 'updated'})
                else:
                    product  = request.env['product.product'].sudo().browse(product_id)
                    new_line = request.env['sale.order.line'].sudo().create({
                        'order_id':        so.id,
                        'product_id':      product_id,
                        'product_uom_qty': qty,
                        'task_id':         int(task_id),
                        'price_unit':      product.list_price,
                        'name':            product.display_name,
                    })
                    results.append({'product_id': product_id, 'qty': qty,
                                    'success': True, 'record_id': new_line.id, 'action': 'created'})
            except Exception as exc:
                results.append({'product_id': product_id, 'qty': qty,
                                'success': False, 'error': str(exc)})
        return {'results': results, 'success': all(r['success'] for r in results)}

    @http.route('/fsm/materials/delete', type='json', auth='user', methods=['POST'], csrf=False)
    def delete_material(self, task_id=None, material_id=None, **kwargs):
        if not task_id or not material_id:
            return {'success': False, 'error': 'task_id and material_id required'}
        task, err = _check_task_access(task_id)
        if err:
            return err
        try:
            line     = request.env['sale.order.line'].sudo().browse(int(material_id))
            if not line.exists():
                return {'success': True}
            line_task_id = getattr(line, 'task_id', None)
            task_so      = task.sudo().sale_order_id
            owned = (
                (line_task_id and line_task_id.id == int(task_id))
                or (task_so and line.order_id.id == task_so.id)
                or (line.order_id and task.partner_id
                    and line.order_id.partner_id.id == task.partner_id.id)
            )
            if not owned:
                return {'success': False, 'error': 'line does not belong to this task'}
            try:
                line.unlink()
                return {'success': True}
            except Exception:
                pass
            try:
                line.write({'product_uom_qty': 0})
                return {'success': True}
            except Exception as exc2:
                return {'success': False, 'error': str(exc2)}
        except Exception as exc:
            return {'success': False, 'error': str(exc)}



    @http.route('/fsm/all_partners', type='json', auth='user', methods=['POST'], csrf=False)
    def get_all_partners(self, **kwargs):
        """Return ALL customers using sudo — any user sees full list."""
        try:
            # Try with customer_rank first
            partners = request.env['res.partner'].sudo().search([
                ('active',        '=', True),
                ('customer_rank', '>',  0),
                ('name',          '!=', False),
            ], order='name asc', limit=5000)

            # Fallback: search by tag or company
            if not partners:
                _logger.info('[FSM] /fsm/all_partners: customer_rank=0, trying fallback')
                partners = request.env['res.partner'].sudo().search([
                    ('active', '=', True),
                    ('name',   '!=', False),
                    '|',
                    ('is_company', '=', True),
                    ('customer_rank', '>=', 0),
                ], order='name asc', limit=5000)

            result = []
            for p in partners:
                if not p.name or not p.name.strip():
                    continue
                # Skip internal users
                if p.user_ids and all(u.share == False for u in p.user_ids):
                    continue
                result.append({
                    'id':    p.id,
                    'name':  p.name.strip(),
                    'city':  p.city or '',
                    'phone': p.phone or '',
                })

            # Last fallback if still empty
            if not result:
                partners2 = request.env['res.partner'].sudo().search([
                    ('active', '=', True),
                    ('name',   '!=', False),
                ], order='name asc', limit=5000)
                result = [{'id': p.id, 'name': p.name.strip(),
                           'city': p.city or '', 'phone': p.phone or ''}
                          for p in partners2 if p.name and p.name.strip()]

            _logger.info('[FSM] /fsm/all_partners: returning %d partners', len(result))
            return {'partners': result, 'count': len(result)}
        except Exception as exc:
            _logger.error('[FSM] /fsm/all_partners error: %s', exc)
            return {'partners': [], 'error': str(exc)}

    # ── NEW: /fsm/projects ─────────────────────────────────────────────────────
    @http.route('/fsm/projects', type='json', auth='user', methods=['POST'], csrf=False)
    def get_fsm_projects(self, **kwargs):
        """Return FSM projects for the emergency-task creation form, each with
        its linked customer (if any) so the app can auto-fill the customer
        field once a project is picked."""
        try:
            projects = request.env['project.project'].sudo().search([
                ('is_fsm', '=', True),
            ], order='name asc', limit=1000)

            # Fallback: some databases don't flag every FSM project with
            # is_fsm (or the field name differs) — rather than show an empty
            # list, fall back to all active projects so the form is always
            # usable, and log clearly which branch was taken.
            used_fallback = False
            if not projects:
                used_fallback = True
                projects = request.env['project.project'].sudo().search([
                    ('active', '=', True),
                ], order='name asc', limit=1000)

            result = [{
                'id':           p.id,
                'name':         p.name or '',
                'partner_id':   p.partner_id.id if p.partner_id else False,
                'partner_name': p.partner_id.name if p.partner_id else False,
            } for p in projects]
            _logger.info(
                '[FSM] /fsm/projects: returning %d projects (fallback=%s)',
                len(result), used_fallback)
            return {'projects': result, 'count': len(result)}
        except Exception as exc:
            _logger.error('[FSM] /fsm/projects error: %s', exc)
            return {'projects': [], 'error': str(exc)}

    # ── NEW: /fsm/worksheet_templates ────────────────────────────────────────
    @http.route('/fsm/worksheet_templates', type='json', auth='user', methods=['POST'], csrf=False)
    def get_worksheet_templates(self, **kwargs):
        try:
            templates = request.env['worksheet.template'].sudo().search(
                [], order='name asc', limit=200)
            result = [{'id': t.id, 'name': t.name or ''} for t in templates]
            return {'templates': result, 'count': len(result)}
        except Exception as exc:
            _logger.error('[FSM] /fsm/worksheet_templates error: %s', exc)
            return {'templates': [], 'error': str(exc)}

    # ── NEW: /fsm/tags ────────────────────────────────────────────────────────
    @http.route('/fsm/tags', type='json', auth='user', methods=['POST'], csrf=False)
    def get_project_tags(self, **kwargs):
        try:
            tags = request.env['project.tags'].sudo().search(
                [], order='name asc', limit=500)
            result = [{'id': t.id, 'name': t.name or ''} for t in tags]
            return {'tags': result, 'count': len(result)}
        except Exception as exc:
            _logger.error('[FSM] /fsm/tags error: %s', exc)
            return {'tags': [], 'error': str(exc)}

    # ── NEW: /fsm/analytic_accounts ──────────────────────────────────────────
    @http.route('/fsm/analytic_accounts', type='json', auth='user', methods=['POST'], csrf=False)
    def get_analytic_accounts(self, **kwargs):
        try:
            accounts = request.env['account.analytic.account'].sudo().search(
                [], order='name asc', limit=500)
            result = [{'id': a.id, 'name': a.name or ''} for a in accounts]
            return {'accounts': result, 'count': len(result)}
        except Exception as exc:
            _logger.error('[FSM] /fsm/analytic_accounts error: %s', exc)
            return {'accounts': [], 'error': str(exc)}

    # ── NEW: /fsm/branches ────────────────────────────────────────────────────
    @http.route('/fsm/branches', type='json', auth='user', methods=['POST'], csrf=False)
    def get_branches(self, **kwargs):
        try:
            branches = request.env['branch.operations'].sudo().search(
                [], order='name asc', limit=500)
            result = [{'id': b.id, 'name': b.name or ''} for b in branches]
            return {'branches': result, 'count': len(result)}
        except Exception as exc:
            _logger.error('[FSM] /fsm/branches error: %s', exc)
            return {'branches': [], 'error': str(exc)}

    # ── NEW: /fsm/sale_order_lines ───────────────────────────────────────────
    @http.route('/fsm/sale_order_lines', type='json', auth='user', methods=['POST'], csrf=False)
    def get_sale_order_lines(self, partner_id=None, **kwargs):
        """Sales Order Item options for a given customer — mirrors the same
        domain used by the field on the task form (billable service lines on
        confirmed orders for that customer)."""
        if not partner_id:
            return {'lines': [], 'error': 'partner_id required'}
        try:
            pid = int(partner_id)
            domain = [
                ('is_downpayment', '=', False),
                ('is_service', '=', True),
                ('is_expense', '=', False),
                ('state', '=', 'sale'),
                '|',
                ('order_partner_id', 'child_of', pid),
                ('order_id.partner_shipping_id', 'child_of', pid),
            ]
            lines = request.env['sale.order.line'].sudo().search(domain, limit=200)
            result = [{
                'id':   l.id,
                'name': f'{l.order_id.name} - {l.product_id.name or l.name or ""}',
            } for l in lines]
            return {'lines': result, 'count': len(result)}
        except Exception as exc:
            _logger.error('[FSM] /fsm/sale_order_lines error: %s', exc)
            return {'lines': [], 'error': str(exc)}

    # ── NEW: /fsm/project_contracts ──────────────────────────────────────────
    @http.route('/fsm/project_contracts', type='json', auth='user', methods=['POST'], csrf=False)
    def get_project_contracts(self, project_id=None, **kwargs):
        """Return the distinct contract numbers already used on tasks of this
        project (the 'Contract Number Old' field — contract_number — which is
        the one actually in use), so the emergency-task form can offer them
        instead of the technician retyping a contract number from scratch."""
        if not project_id:
            return {'contracts': [], 'error': 'project_id required'}
        try:
            tasks = request.env['project.task'].sudo().search([
                ('project_id', '=', int(project_id)),
                ('contract_number', '!=', False),
            ], limit=2000)
            seen, result = set(), []
            for t in tasks:
                cn = (t.contract_number or '').strip()
                if cn and cn not in seen:
                    seen.add(cn)
                    result.append(cn)
            result.sort()
            return {'contracts': result, 'count': len(result)}
        except Exception as exc:
            _logger.error('[FSM] /fsm/project_contracts error: %s', exc)
            return {'contracts': [], 'error': str(exc)}

    @http.route('/fsm/project_contract_options', type='json', auth='user', methods=['POST'], csrf=False)
    def get_project_contract_options(self, **kwargs):
        try:
            tasks = request.env['project.task'].sudo().search([
                ('project_id', '!=', False),
                ('contract_number', '!=', False),
            ], limit=5000)
            seen, result = set(), []
            for t in tasks:
                cn = (t.contract_number or '').strip()
                if not cn:
                    continue
                key = (t.project_id.id, cn)
                if key in seen:
                    continue
                seen.add(key)
                result.append({
                    'project_id':   t.project_id.id,
                    'project_name': t.project_id.name or '',
                    'partner_name': t.project_id.partner_id.name if t.project_id.partner_id else False,
                    'contract_number': cn,
                })
            result.sort(key=lambda r: (r['project_name'], r['contract_number']))
            return {'options': result, 'count': len(result)}
        except Exception as exc:
            _logger.error('[FSM] /fsm/project_contract_options error: %s', exc)
            return {'options': [], 'error': str(exc)}

    def _get_emergency_type_ids(self):
        """fs.task.type records matching 'emergency' — shared by the
        contract-lookup (to exclude them) and task creation (to set them)."""
        types = request.env['fs.task.type'].sudo().search([
            '|', '|', '|',
            ('name', 'ilike', 'emergency'),
            ('name', 'ilike', 'urgent'),
            ('name', 'ilike', 'طارئ'),
            ('name', 'ilike', 'طوارئ'),
        ])
        return types

    # ── NEW: /fsm/contract_details ───────────────────────────────────────────
    @http.route('/fsm/contract_details', type='json', auth='user', methods=['POST'], csrf=False)
    def get_contract_details(self, project_id=None, contract_number=None, **kwargs):
        """Given a project + an existing contract number, return the field
        values from the most recent NON-emergency task under that contract
        (periodic/regular visits), so the emergency-task form can auto-fill
        everything except project and contract number using clean, real
        maintenance data rather than a previous emergency task."""
        if not project_id or not contract_number:
            return {'error': 'project_id and contract_number required'}
        try:
            emergency_types = self._get_emergency_type_ids()
            domain = [
                ('project_id', '=', int(project_id)),
                ('contract_number', '=', contract_number),
            ]
            if emergency_types:
                domain.append(('fs_task_type_id', 'not in', emergency_types.ids))

            task = request.env['project.task'].sudo().search(
                domain, order='write_date desc, id desc', limit=1)

            # Fallback: if every task under this contract happens to be an
            # emergency one, still return something rather than nothing.
            if not task:
                task = request.env['project.task'].sudo().search([
                    ('project_id', '=', int(project_id)),
                    ('contract_number', '=', contract_number),
                ], order='write_date desc, id desc', limit=1)

            if not task:
                return {'error': 'no task found for this contract'}

            return {
                'partner_id':          task.partner_id.id if task.partner_id else False,
                'partner_name':        task.partner_id.name if task.partner_id else False,
                'partner_phone':       task.partner_phone or False,
                'worksheet_template_id':   task.worksheet_template_id.id if task.worksheet_template_id else False,
                'worksheet_template_name': task.worksheet_template_id.name if task.worksheet_template_id else False,
                'tag_ids':             [{'id': t.id, 'name': t.name} for t in task.tag_ids],
                'analytic_account_id':     task.analytic_account_id.id if task.analytic_account_id else False,
                'analytic_account_name':   task.analytic_account_id.name if task.analytic_account_id else False,
                'branch_id':            task.branch_id.id if task.branch_id else False,
                'branch_name':          task.branch_id.name if task.branch_id else False,
                'under_warranty':       bool(task.under_warranty),
                'sale_line_id':         task.sale_line_id.id if task.sale_line_id else False,
                'sale_line_name':       task.sale_line_id.display_name if task.sale_line_id else False,
                'description':          task.description or False,
            }
        except Exception as exc:
            _logger.error('[FSM] /fsm/contract_details error: %s', exc)
            return {'error': str(exc)}

    @http.route('/fsm/task/create_emergency', type='json', auth='user', methods=['POST'], csrf=False)
    def create_emergency_task(self, partner_id=None, project_id=None,
                               description=None, contract_number=None,
                               worksheet_template_id=None, tag_ids=None,
                               analytic_account_id=None, branch_id=None,
                               partner_phone=None, under_warranty=None,
                               sale_line_id=None, **kwargs):
        """Create an emergency task with auto sequence name.

        project_id is now required: it picks the actual project the technician
        selected in the app (previously this always grabbed whichever FSM
        project happened to be first in the database, regardless of customer).

        All other params are optional extra fields from the task form the
        technician can fill in from the app; task type and assignee stay
        automatic (emergency type, current logged-in user) and are never
        taken from the app. Planned date is not settable from the app —
        it's always stamped with the creation time.
        """
        if not partner_id:
            return {'success': False, 'error': 'partner_id required'}
        if not project_id:
            return {'success': False, 'error': 'project_id required'}
        uid = request.env.uid
        now = _utc_now_dt()
        try:
            partner = request.env['res.partner'].sudo().browse(int(partner_id))
            if not partner.exists():
                return {'success': False, 'error': 'partner not found'}

            project = request.env['project.project'].sudo().browse(int(project_id))
            if not project.exists():
                return {'success': False, 'error': 'project not found'}

            # ── Auto sequence: Emergency-001, Emergency-002, ... ──────────
            existing = request.env['project.task'].sudo().search_count([
                ('name', 'like', 'Emergency-'),
            ])
            seq_num  = existing + 1
            task_name = f'Emergency-{seq_num:03d}'

            # ── Find first non-done stage for this project ─────────────────
            done_kws = ['done', 'complet', 'finish', 'close', 'تنفيذ', 'منجز']
            stages   = request.env['project.task.type'].sudo().search(
                [('project_ids', 'in', [project.id])], order='sequence asc')
            new_stage = next(
                (s for s in stages if not any(kw in (s.name or '').lower() for kw in done_kws)),
                None)

            # ── Find emergency task type (always automatic, never from app) ─
            emergency_type = self._get_emergency_type_ids()[:1]

            # ── Create task ───────────────────────────────────────────────
            vals = {
                'name':               task_name,
                'partner_id':         partner.id,
                'project_id':         project.id,
                'user_ids':           [(4, uid)],
                'planned_date_begin': now,
                'priority':           '1',
            }
            if new_stage:            vals['stage_id']            = new_stage.id
            if emergency_type:       vals['fs_task_type_id']     = emergency_type.id
            if description:          vals['description']         = description
            if contract_number:      vals['contract_number']     = contract_number
            if worksheet_template_id:vals['worksheet_template_id'] = int(worksheet_template_id)
            if tag_ids:               vals['tag_ids']              = [(6, 0, [int(i) for i in tag_ids])]
            if analytic_account_id:   vals['analytic_account_id']  = int(analytic_account_id)
            if branch_id:             vals['branch_id']            = int(branch_id)
            if partner_phone:         vals['partner_phone']        = partner_phone
            if under_warranty is not None: vals['under_warranty']  = bool(under_warranty)
            if sale_line_id:          vals['sale_line_id']         = int(sale_line_id)

            task = request.env['project.task'].sudo().create(vals)
            request.env.cr.commit()

            _logger.info(
                '[FSM] create_emergency: id=%d name=%s partner=%s project=%s uid=%d',
                task.id, task_name, partner.name, project.name, uid)

            return {'success': True, 'task': self._task_to_dict(task)}

        except Exception as exc:
            _logger.error('[FSM] create_emergency error: %s', exc)
            return {'success': False, 'error': str(exc)}

class FSMTaskActionsController(http.Controller):

    @http.route('/fsm/task/start', type='json', auth='user', methods=['POST'], csrf=False)
    def task_start(self, task_id=None, user_lat=None, user_lng=None, **kwargs):
        if not task_id:
            return {'success': False, 'error': 'task_id required'}
        task, err = _check_task_access(task_id)
        if err:
            return err
        if not _check_partner_location(task):
            return {'success': False, 'error': 'no_location',
                    'message': ('Customer location is not set. '
                                'Please add the Google Maps link or coordinates '
                                'in the customer profile before starting this task.')}
        geo_ok, distance_m, restriction_m = _check_geofence(task, user_lat, user_lng)
        if not geo_ok:
            msg = (
                f'You are {round(distance_m)}m away from the customer location '
                f'(maximum allowed: {restriction_m}m). '
                'Please move closer before starting this task.'
            ) if distance_m is not None else (
                f'Customer GPS coordinates are not set. '
                f'Please ask the admin to geocode the customer address '
                f'(geofence restriction: {restriction_m}m).'
            )
            return {
                'success':       False,
                'error':         'outside_geofence',
                'distance_m':    round(distance_m, 1) if distance_m is not None else None,
                'restriction_m': restriction_m,
                'message':       msg,
            }
        uid = request.env.uid
        try:
            is_portal = _is_portal_user()
            if is_portal:
                portal_start = _timer_start_portal(task, uid)
                _sync_internal_user_timer(task, 'start', timer_start_dt=portal_start)
            else:
                timer = _get_or_create_timer_record(task, uid)
                timer.action_timer_start()
                request.env.cr.commit()
            timer_state     = _get_timer_state(task, uid)
            timer_start_iso = (
                timer_state['timer_start'].strftime('%Y-%m-%dT%H:%M:%S.%f') + 'Z'
                if timer_state['timer_start'] else None
            )
            partner     = task.sudo().partner_id
            partner_lat = partner_lng = manual_link = None
            if partner:
                p_lat, p_lng = _resolve_partner_coords(partner)
                if abs(p_lat) > 0.0001 and abs(p_lng) > 0.0001:
                    partner_lat, partner_lng = p_lat, p_lng
                manual_link = (partner.sudo().google_map_link_manual or '').strip() or None
                if not manual_link and partner_lat and partner_lng:
                    manual_link = _build_maps_url(partner_lat, partner_lng)
            return {
                'success':                True,
                'timer_start':            timer_start_iso,
                'is_running':             timer_state['is_running'],
                'is_paused':              timer_state['is_paused'],
                'server_time':            _utc_now_str_precise(),
                'partner_latitude':       partner_lat,
                'partner_longitude':      partner_lng,
                'google_map_link_manual': manual_link,
                'distance_m':             round(distance_m, 1) if distance_m is not None else None,
                'restriction_m':          restriction_m,
            }
        except Exception as exc:
            _logger.error('[FSM] task_start error: %s', exc)
            return {'success': False, 'error': str(exc)}

    @http.route('/fsm/task/pause', type='json', auth='user', methods=['POST'], csrf=False)
    def task_pause(self, task_id=None, **kwargs):
        if not task_id:
            return {'success': False, 'error': 'task_id required'}
        task, err = _check_task_access(task_id)
        if err:
            return err
        uid = request.env.uid
        try:
            is_portal = _is_portal_user()
            if is_portal:
                _timer_pause_portal(task, uid)
                _sync_internal_user_timer(task, 'pause')
            else:
                timer = _get_or_create_timer_record(task, uid)
                timer.action_timer_pause()
                request.env.cr.commit()
            timer_state          = _get_timer_state(task, uid)
            current_session_secs = _get_current_session_seconds(task, uid)
            return {
                'success':        True,
                'timer_start':    timer_state['timer_start'].strftime('%Y-%m-%dT%H:%M:%S.%f') + 'Z'
                                  if timer_state['timer_start'] else None,
                'timer_pause':    timer_state['timer_pause'].strftime('%Y-%m-%dT%H:%M:%S.%f') + 'Z'
                                  if timer_state['timer_pause'] else None,
                'is_running':     timer_state['is_running'],
                'is_paused':      timer_state['is_paused'],
                'paused_seconds': current_session_secs,
                'server_time':    _utc_now_str_precise(),
            }
        except Exception as exc:
            _logger.error('[FSM] task_pause error: %s', exc)
            return {'success': False, 'error': str(exc)}

    @http.route('/fsm/task/resume', type='json', auth='user', methods=['POST'], csrf=False)
    def task_resume(self, task_id=None, **kwargs):
        if not task_id:
            return {'success': False, 'error': 'task_id required'}
        task, err = _check_task_access(task_id)
        if err:
            return err
        uid = request.env.uid
        try:
            is_portal = _is_portal_user()
            if is_portal:
                portal_start = _timer_resume_portal(task, uid)
                _sync_internal_user_timer(task, 'resume', timer_start_dt=portal_start)
            else:
                timer = _get_or_create_timer_record(task, uid)
                timer.action_timer_resume()
                request.env.cr.commit()
            timer_state = _get_timer_state(task, uid)
            return {
                'success':     True,
                'timer_start': timer_state['timer_start'].strftime('%Y-%m-%dT%H:%M:%S.%f') + 'Z'
                               if timer_state['timer_start'] else None,
                'is_running':  timer_state['is_running'],
                'is_paused':   timer_state['is_paused'],
                'server_time': _utc_now_str_precise(),
            }
        except Exception as exc:
            _logger.error('[FSM] task_resume error: %s', exc)
            return {'success': False, 'error': str(exc)}

    @http.route('/fsm/task/complete', type='json', auth='user', methods=['POST'], csrf=False)
    def task_complete(self, task_id=None, elapsed_seconds=None, elapsed_hours=None,
                      description=None, bypass_location_check=False,
                      user_lat=None, user_lng=None,
                      worksheet_model=None, worksheet_values=None,
                      worksheet_record_id=None, **kwargs):
        if not task_id:
            return {'success': False, 'error': 'task_id required'}
        task, err = _check_task_access(task_id)
        if err:
            return err
        task_already_done = _is_task_done(task)
        if not bypass_location_check and not _check_partner_location(task):
            return {'success': False, 'error': 'no_location',
                    'message': ('Customer location is not set. '
                                'Please add the Google Maps link in the customer profile '
                                'before completing this task.')}
        geo_ok, distance_m, restriction_m = _check_geofence(task, user_lat, user_lng)
        if not geo_ok:
            msg = (
                f'You are {round(distance_m)}m away from the customer location '
                f'(maximum allowed: {restriction_m}m). '
                'Please move closer before completing this task.'
            ) if distance_m is not None else (
                f'Customer GPS coordinates are not set. '
                f'Please ask the admin to geocode the customer address '
                f'(geofence restriction: {restriction_m}m).'
            )
            return {
                'success':       False,
                'error':         'outside_geofence',
                'distance_m':    round(distance_m, 1) if distance_m is not None else None,
                'restriction_m': restriction_m,
                'message':       msg,
            }
        uid         = request.env.uid
        description = description or 'Maintenance visit'
        results     = {}

        # ── Resolve elapsed time ──────────────────────────────────────────────
        server_timer_seconds = _get_current_session_seconds(task, uid)

        if elapsed_seconds is not None and int(float(elapsed_seconds)) > 0:
            session_seconds = int(float(elapsed_seconds))
        elif elapsed_hours is not None and float(elapsed_hours) > 0:
            session_seconds = int(round(float(elapsed_hours) * 3600.0))
        else:
            session_seconds = int(server_timer_seconds)

        _logger.info(
            '[FSM] task_complete id=%s | app_secs=%s | app_hrs=%s '
            '| server_secs=%.1f | resolved=%d secs (%.4f hrs)',
            task_id, elapsed_seconds, elapsed_hours,
            server_timer_seconds, session_seconds, session_seconds / 3600.0
        )

        session_hours = session_seconds / 3600.0
        ts_id = _create_timesheet(task, session_seconds, description, unit='seconds', uid=uid)
        results['timesheet_id'] = ts_id
        is_portal = _is_portal_user()
        try:
            if is_portal:
                _timer_stop_portal(task, uid)
                _sync_internal_user_timer(task, 'stop')
            else:
                TimerModel = request.env['timer.timer'].sudo()
                timer = TimerModel.search([
                    ('res_model', '=', 'project.task'),
                    ('res_id',    '=', task.id),
                    ('user_id',   '=', uid),
                ], limit=1)
                if timer:
                    timer.write({'timer_start': False, 'timer_pause': False})
                task.sudo().write({'timer_start': False})
                request.env.cr.commit()
        except Exception as exc:
            _logger.warning('[FSM] complete: stop timer error (non-fatal): %s', exc)
        # ── Stage is intentionally NOT changed here ─────────────────────────────
        # Completing a task from the mobile app must never move/hide the task
        # in Odoo. There is no "done" stage in this setup — the task stays in
        # whatever stage it was in. We record the completion on a dedicated
        # field instead, which the recurrence hide/reappear logic in
        # /fsm/my_tasks reads from.
        try:
            task.sudo().write({'fs_mobile_last_complete': fields.Datetime.now()})
        except Exception as exc:
            _logger.warning('[FSM] complete: fs_mobile_last_complete write error: %s', exc)

        # ── Auto-save the worksheet with whatever values the app sent ──────────
        worksheet_result = None
        if worksheet_model and worksheet_values:
            worksheet_result = _complete_worksheet(
                task, worksheet_model, worksheet_values, worksheet_record_id
            )
        results['worksheet']         = worksheet_result
        results['stage_id']          = task.stage_id.id if task.stage_id else False
        results['stage_ok']          = True
        results['success']           = True
        results['session_seconds']   = session_seconds
        results['session_hours']     = round(session_hours, 4)
        results['total_hours']       = float(task.sudo().effective_hours or 0)
        results['task_already_done'] = task_already_done
        return results

    @http.route('/fsm/task/location', type='json', auth='user', methods=['POST'], csrf=False)
    def task_location(self, task_id=None, **kwargs):
        if not task_id:
            return {'success': False, 'error': 'task_id required'}
        task, err = _check_task_access(task_id)
        if err:
            return {'success': False, **err}
        partner = task.sudo().partner_id
        if not partner:
            return {'success': True, 'has_location': False,
                    'partner_latitude': None, 'partner_longitude': None,
                    'google_map_link': None, 'google_map_link_manual': None,
                    'restriction_m': 0}
        partner_sudo  = request.env['res.partner'].sudo().browse(partner.id)
        manual_link   = (partner_sudo.google_map_link_manual or '').strip() or None
        google_link = (
                          partner_sudo.google_map_link().strip()
                          if callable(partner_sudo.google_map_link)
                          else (partner_sudo.google_map_link or '').strip()
                      ) or None
        restriction_m = int(partner_sudo.restriction_m or 0)
        p_lat, p_lng = _resolve_partner_coords(partner_sudo)
        lat = p_lat if abs(p_lat) > 0.0001 else None
        lng = p_lng if abs(p_lng) > 0.0001 else None
        if not manual_link and lat is not None and lng is not None:
            manual_link = _build_maps_url(lat, lng)
        has_location = bool(manual_link) or (lat is not None)
        return {
            'success':                True,
            'has_location':           has_location,
            'partner_latitude':       lat,
            'partner_longitude':      lng,
            'google_map_link':        google_link,
            'google_map_link_manual': manual_link,
            'restriction_m':          restriction_m,
        }

    @http.route('/fsm/task/timer_info', type='json', auth='user', methods=['POST'], csrf=False)
    def task_timer_info(self, task_id=None, **kwargs):
        if not task_id:
            return {'error': 'task_id required'}
        task, err = _check_task_access(task_id)
        if err:
            return err
        t   = task.sudo()
        uid = request.env.uid
        TimerModel = request.env['timer.timer'].sudo()
        timer = TimerModel.search([
            ('res_model', '=', 'project.task'),
            ('res_id',    '=', t.id),
            ('user_id',   '=', uid),
        ], limit=1)
        is_running = is_paused = False
        timer_start_iso = timer_pause_iso = None
        paused_seconds  = 0.0
        if timer and timer.timer_start:
            if not timer.timer_pause:
                is_running      = True
                timer_start_iso = timer.timer_start.strftime('%Y-%m-%dT%H:%M:%S.%f') + 'Z'
            else:
                is_paused       = True
                timer_pause_iso = timer.timer_pause.strftime('%Y-%m-%dT%H:%M:%S.%f') + 'Z'
                paused_seconds  = max(0.0,
                    (timer.timer_pause - timer.timer_start).total_seconds())
        server_time_iso = _utc_now_str_precise()
        return {
            'id':                 t.id,
            'timer_start':        timer_start_iso,
            'timer_pause':        timer_pause_iso,
            'paused_seconds':     paused_seconds,
            'is_running':         is_running,
            'is_paused':          is_paused,
            'has_active_session': is_running or is_paused,
            'total_hours_spent':  float(t.total_hours_spent or 0),
            'stage_id':           [t.stage_id.id, t.stage_id.name] if t.stage_id else False,
            'server_time':        server_time_iso,
        }