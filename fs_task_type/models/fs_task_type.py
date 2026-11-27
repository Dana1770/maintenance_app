from odoo import models, fields


class FsTaskType(models.Model):
    _name = 'fs.task.type'
    _description = 'Field Service Task Type'

    name = fields.Char(string='Name', required=True, translate=True)
    worksheet_template_id = fields.Many2one(
        'worksheet.template',
        string='Worksheet Template',
    )
