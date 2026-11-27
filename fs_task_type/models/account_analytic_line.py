# -- coding: utf-8 --
from odoo import models, fields, api


class AccountAnalyticLine(models.Model):
    _inherit = 'account.analytic.line'

    # Replaces the standard "Employee" (employee_id -> hr.employee) column
    # in the Timesheets tab with a field that works directly off res.users.
    # Picking a user here automatically finds (or creates) the matching
    # hr.employee behind the scenes, so nobody has to set up an Employee
    # record manually before logging time.
    fs_timesheet_user_id = fields.Many2one(
        'res.users',
        string='Employee',
        compute='_compute_fs_timesheet_user_id',
        inverse='_inverse_fs_timesheet_user_id',
        store=False,
    )

    @api.depends('employee_id', 'employee_id.user_id')
    def _compute_fs_timesheet_user_id(self):
        for rec in self:
            rec.fs_timesheet_user_id = rec.employee_id.user_id or False

    def _inverse_fs_timesheet_user_id(self):
        Employee = self.env['hr.employee'].sudo()
        for rec in self:
            user = rec.fs_timesheet_user_id
            if not user:
                continue
            employee = Employee.search([('user_id', '=', user.id)], limit=1)
            if not employee:
                employee = Employee.create({
                    'name': user.name or user.login,
                    'user_id': user.id,
                    'work_email': user.email or False,
                    'company_id': user.company_id.id if user.company_id else False,
                    'active': True,
                })
            rec.employee_id = employee.id
