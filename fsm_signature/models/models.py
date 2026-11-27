import base64
import logging
from datetime import datetime, timezone

from odoo import models, fields, api, http
from odoo.http import request

_logger = logging.getLogger(__name__)


class ProjectTaskSignature(models.Model):
    _inherit = 'project.task'

    x_customer_signature = fields.Binary(
        string='Customer Signature',
        attachment=True,
        help='PNG image of the customer signature captured in the mobile app.',
    )

    x_customer_signature_date = fields.Datetime(
        string='Signature Date',
        readonly=True,
        help='UTC timestamp when the customer signed.',
    )

    x_customer_signed = fields.Boolean(
        string='Customer Signed',
        compute='_compute_customer_signed',
        store=True,
        help='True when a customer signature has been captured.',
    )

    @api.depends('x_customer_signature')
    def _compute_customer_signed(self):
        for rec in self:
            rec.x_customer_signed = bool(rec.x_customer_signature)


class FSMSignatureController(http.Controller):

    @http.route(
        '/fsm/task/signature/save',
        type='json',
        auth='user',
        methods=['POST'],
        csrf=False,
    )
    def save_customer_signature(
        self,
        task_id=None,
        signature_b64=None,
        filename=None,
        **kwargs,
    ):
        if not task_id:
            return {'success': False, 'error': 'task_id is required'}
        if not signature_b64:
            return {'success': False, 'error': 'signature_b64 is required'}

        try:
            task_id = int(task_id)
        except (TypeError, ValueError):
            return {'success': False, 'error': 'task_id must be an integer'}

        task = request.env['project.task'].sudo().browse(task_id)
        if not task.exists():
            return {'success': False, 'error': f'Task {task_id} not found'}

        uid = request.env.uid
        user = request.env['res.users'].sudo().browse(uid)
        is_assigned = uid in task.user_ids.ids
        is_internal = not user.share
        is_partner  = (
            task.partner_id
            and user.partner_id
            and task.partner_id.id == user.partner_id.id
        )
        is_employee = bool(
            request.env['hr.employee'].sudo().search(
                [('user_id', '=', uid)], limit=1
            )
        )
        if not (is_assigned or is_internal or is_partner or is_employee):
            return {'success': False, 'error': 'access denied'}

        try:
            image_bytes = base64.b64decode(signature_b64)
        except Exception as exc:
            _logger.warning('[FSM Signature] base64 decode error: %s', exc)
            return {'success': False, 'error': f'Invalid base64 data: {exc}'}

        if not filename:
            ts = datetime.now(timezone.utc).strftime('%Y%m%d_%H%M%S')
            filename = f'customer_signature_{task_id}_{ts}.png'

        try:
            task.write({
                'x_customer_signature':      base64.b64encode(image_bytes).decode(),
                'x_customer_signature_date': fields.Datetime.now(),
            })
            _logger.info(
                '[FSM Signature] x_customer_signature written on task %s by uid %s',
                task_id, uid,
            )
        except Exception as exc:
            _logger.error('[FSM Signature] task.write error: %s', exc)
            return {'success': False, 'error': f'Could not write signature field: {exc}'}

        attachment_id = None
        try:
            attachment = request.env['ir.attachment'].sudo().create({
                'name':        filename,
                'type':        'binary',
                'datas':       base64.b64encode(image_bytes).decode(),
                'res_model':   'project.task',
                'res_id':      task_id,
                'mimetype':    'image/png',
                'description': (
                    f'Customer signature captured via mobile app on '
                    f'{fields.Datetime.now()}'
                ),
            })
            attachment_id = attachment.id
            _logger.info(
                '[FSM Signature] ir.attachment created id=%s task=%s uid=%s',
                attachment_id, task_id, uid,
            )
        except Exception as exc:
            _logger.warning(
                '[FSM Signature] ir.attachment create error (non-fatal): %s', exc
            )

        try:
            request.env.cr.commit()
        except Exception as exc:
            _logger.error('[FSM Signature] commit error: %s', exc)
            return {'success': False, 'error': f'Database commit failed: {exc}'}

        return {
            'success':       True,
            'attachment_id': attachment_id,
            'message':       'Signature saved successfully.',
        }

    # ─────────────────────────────────────────────────────────────────────────
    # NEW ENDPOINT — fetch signature bytes (works for portal users via sudo)
    # ─────────────────────────────────────────────────────────────────────────
    @http.route(
        '/fsm/task/signature/fetch',
        type='json',
        auth='user',
        methods=['POST'],
        csrf=False,
    )
    def fetch_customer_signature(self, task_id=None, **kwargs):
        """
        Returns the signature PNG as base64.
        Uses sudo() so portal users (isPortal=true) can retrieve it.
        """
        if not task_id:
            return {'success': False, 'error': 'task_id is required'}
        try:
            task_id = int(task_id)
        except (TypeError, ValueError):
            return {'success': False, 'error': 'task_id must be an integer'}

        task = request.env['project.task'].sudo().browse(task_id)
        if not task.exists():
            return {'success': False, 'error': f'Task {task_id} not found'}

        sig = task.x_customer_signature
        if not sig:
            return {'success': True, 'has_signature': False, 'signature_b64': None}

        # sig is bytes or str depending on Odoo version — normalise to str
        sig_str = sig.decode() if isinstance(sig, bytes) else sig

        sig_date = None
        if task.x_customer_signature_date:
            sig_date = task.x_customer_signature_date.strftime('%Y-%m-%dT%H:%M:%SZ')

        _logger.info('[FSM Signature] fetch OK task=%s uid=%s', task_id, request.env.uid)
        return {
            'success':        True,
            'has_signature':  True,
            'signature_b64':  sig_str,
            'signature_date': sig_date,
        }

    @http.route(
        '/fsm/task/signature/status',
        type='json',
        auth='user',
        methods=['POST'],
        csrf=False,
    )
    def get_signature_status(self, task_id=None, **kwargs):
        if not task_id:
            return {'success': False, 'error': 'task_id is required'}
        try:
            task_id = int(task_id)
        except (TypeError, ValueError):
            return {'success': False, 'error': 'task_id must be an integer'}

        task = request.env['project.task'].sudo().browse(task_id)
        if not task.exists():
            return {'success': False, 'error': f'Task {task_id} not found'}

        sig_date = None
        if task.x_customer_signature_date:
            sig_date = task.x_customer_signature_date.strftime('%Y-%m-%dT%H:%M:%SZ')

        return {
            'success':        True,
            'has_signature':  bool(task.x_customer_signature),
            'signature_date': sig_date,
        }