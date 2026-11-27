import logging
import requests
from odoo import models, fields, api
from odoo.exceptions import UserError

_logger = logging.getLogger(__name__)


class ResPartner(models.Model):
    _inherit = 'res.partner'

    global_location_number = fields.Char()

    google_map_link = fields.Char(
        string='Google Maps Link (Generated)',
        compute='_compute_google_map_link',
        store=False,
        readonly=True,
        help='Auto-generated Google Maps link based on latitude and longitude.',
    )

    google_map_link_manual = fields.Char(
        string='Google Maps Link (Manual)',
        help='Enter a custom Google Maps link to use for navigation.',
    )

    @api.depends('partner_latitude', 'partner_longitude')
    def _compute_google_map_link(self):
        for partner in self:
            lat = partner.partner_latitude
            lng = partner.partner_longitude
            if lat and lng:
                partner['google_map_link'] = (
                    f'https://www.google.com/maps?q={lat},{lng}'
                )
            else:
                partner['google_map_link'] = ''

    def action_generate_geoposition(self):

        for partner in self:
            address_parts = []
            if partner.street:
                address_parts.append(partner.street)
            if partner.street2:
                address_parts.append(partner.street2)
            if partner.city:
                address_parts.append(partner.city)
            if partner.state_id:
                address_parts.append(partner.state_id.name)
            if partner.zip:
                address_parts.append(partner.zip)
            if partner.country_id:
                address_parts.append(partner.country_id.name)

            if not address_parts:
                raise UserError(
                    f'Partner "{partner.name}" has no address to geocode. '
                    'Please fill in the address fields first.'
                )

            full_address = ', '.join(address_parts)
            _logger.info('Geocoding address: %s', full_address)

            try:
                response = requests.get(
                    'https://nominatim.openstreetmap.org/search',
                    params={'q': full_address, 'format': 'json', 'limit': 1},
                    headers={'User-Agent': 'OdooPartnerGmaps/18.0'},
                    timeout=10,
                )
                response.raise_for_status()
                results = response.json()
            except requests.exceptions.Timeout:
                raise UserError(
                    'Geocoding request timed out. '
                    'Please check your internet connection and try again.'
                )
            except requests.exceptions.RequestException as e:
                raise UserError(f'Geocoding request failed: {e}')

            if not results:
                raise UserError(
                    f'Could not find coordinates for:\n{full_address}\n\n'
                    'Please verify the address or enter coordinates manually.'
                )

            partner.write({
                'partner_latitude': float(results[0]['lat']),
                'partner_longitude': float(results[0]['lon']),
            })

        return {
            'type': 'ir.actions.client',
            'tag': 'display_notification',
            'params': {
                'title': 'Success',
                'message': 'Coordinates updated. Google Maps link is ready!',
                'type': 'success',
                'sticky': False,
            },
        }

    def action_open_generated_map(self):
        self.ensure_one()
        if not self.partner_latitude or not self.partner_longitude:
            raise UserError(
                'No coordinates available. '
                'Please click "Generate Map Link" first.'
            )
        url = (
            f'https://www.google.com/maps?q='
            f'{self.partner_latitude},{self.partner_longitude}'
        )
        return {'type': 'ir.actions.act_url', 'url': url, 'target': 'new'}

    def action_open_manual_map(self):
        self.ensure_one()
        if not self.google_map_link_manual:
            raise UserError(
                'No manual Google Maps link entered. '
                'Please fill in the "Google Maps Link (Manual)" field.'
            )
        return {
            'type': 'ir.actions.act_url',
            'url': self.google_map_link_manual,
            'target': 'new',
        }
