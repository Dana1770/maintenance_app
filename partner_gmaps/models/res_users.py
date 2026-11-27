from odoo import models, fields


class ResUsers(models.Model):
    _inherit = 'res.users'

    google_map_link = fields.Char(
        related='partner_id.google_map_link',
        string='Google Maps Link (Generated)',
        readonly=True,
    )
    google_map_link_manual = fields.Char(
        related='partner_id.google_map_link_manual',
        string='Google Maps Link (Manual)',
        readonly=False,
    )
