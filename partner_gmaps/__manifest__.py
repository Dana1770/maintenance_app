{
    'name': 'Partner Google Maps Location',
    'version': '18.0.1.0.0',
    'summary': 'Generate Google Maps links from partner addresses',
    'description': """
        Adds Google Maps functionality to res.partner:
        - Auto-generates latitude/longitude from address
        - Computed Google Maps link field
        - Button to generate the link
        - Button to open Google Maps in browser
        - Manual override link field with navigation button
    """,
    'author': 'Custom',
    'category': 'Contacts',
    'depends': ['contacts', 'base_geolocalize'],
    'data': [
        'views/res_partner_views.xml',
    ],

    'installable': True,
    'application': False,
    'license': 'LGPL-3',
}
