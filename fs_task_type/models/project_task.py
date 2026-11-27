# -- coding: utf-8 --
from odoo import models, fields, api


class ProjectTask(models.Model):
    _inherit = 'project.task'

    fs_task_type_id = fields.Many2one(
        'fs.task.type',
        string='Task Type',
        groups=False,
    )

    # Set by the mobile app's /fsm/task/complete route. Replaces the old
    # "did we move the stage to done" check so completing a task from the
    # app never changes its Odoo stage, while the recurrence hide/reappear
    # logic in /fsm/my_tasks still has a reliable signal to work with.
    fs_mobile_last_complete = fields.Datetime(
        string='Last Mobile Completion',
        copy=False,
        help='Timestamp of the last time this task was marked complete from the mobile app.',
    )


    @api.onchange('fs_task_type_id')
    def _onchange_fs_task_type_id(self):
        if self.fs_task_type_id:
            self.worksheet_template_id = self.fs_task_type_id.worksheet_template_id
        else:
            self.worksheet_template_id = False


class ResPartner(models.Model):
    _inherit = 'res.partner'

    restriction_m = fields.Integer(
        string='Geofence Restriction (m)',
        default=0,
        help=(
            'Maximum distance in metres within which a field technician must be '
            'located to start or complete a task for this customer. '
            'Set to 0 to disable the geofence check entirely.'
        ),
    )


