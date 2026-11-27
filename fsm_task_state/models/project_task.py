from odoo import models, api, _, fields, SUPERUSER_ID
from odoo.exceptions import UserError

PROTECTED_STAGE_NAMES = {'New', 'In Progress', 'Done', 'Finish', 'Cancelled'}

STAGES = [
    ('New',         1, False),
    ('In Progress', 2, False),
    ('Done',        3, False),
    ('Finish',      4, False),
    ('Cancelled',   5, True),
]


class ProjectTaskType(models.Model):
    _inherit = 'project.task.type'

    is_protected = fields.Boolean(
        string='Protected Stage',
        default=False,
    )

    def write(self, vals):
        # السماح بالكتابة في الحالات دي:
        # 1. SUPERUSER (Odoo نفسه وقت install/update)
        # 2. env.su (sudo call)
        # 3. install_mode context
        # 4. bypass context صريح
        is_odoo_internal = (
            self.env.uid == SUPERUSER_ID
            or self.env.su
            or self.env.context.get('install_mode')
            or self.env.context.get('_bypass_stage_protection')
        )

        if not is_odoo_internal:
            protected = self.filtered(
                lambda s: s.is_protected or s.name in PROTECTED_STAGE_NAMES
            )
            if protected:
                forbidden = set(vals.keys()) - {'project_ids', 'sequence'}
                if forbidden:
                    raise UserError(
                        _('لا يمكن تعديل المراحل الأساسية المحمية:\n- %s')
                        % '\n- '.join(protected.mapped('name'))
                    )
        return super().write(vals)

    def unlink(self):
        is_odoo_internal = (
            self.env.uid == SUPERUSER_ID
            or self.env.su
            or self.env.context.get('install_mode')
            or self.env.context.get('_bypass_stage_protection')
        )
        if not is_odoo_internal:
            protected = self.filtered(
                lambda s: s.is_protected or s.name in PROTECTED_STAGE_NAMES
            )
            if protected:
                raise UserError(
                    _('لا يمكن حذف المراحل الأساسية المحمية:\n- %s')
                    % '\n- '.join(protected.mapped('name'))
                )
        return super().unlink()


class ProjectProject(models.Model):
    _inherit = 'project.project'

    @api.model_create_multi
    def create(self, vals_list):
        """ربط الـ protected stages بأي project جديد تلقائياً."""
        projects = super().create(vals_list)
        protected_stages = self.env['project.task.type'].sudo().search(
            [('is_protected', '=', True)]
        )
        if protected_stages:
            protected_stages.sudo().with_context(
                _bypass_stage_protection=True
            ).write({
                'project_ids': [(4, p.id) for p in projects]
            })
        return projects
