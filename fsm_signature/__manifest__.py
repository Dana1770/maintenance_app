# -*- coding: utf-8 -*-
{
    'name': "FSM Customer Signature",
    'summary': "Capture and store customer signatures on Field Service tasks",
    'description': """
        Adds a Customer Signature section to project.task forms (including FSM tasks).
        Signatures are captured via the mobile app and displayed in Odoo.
    """,
    'author': "Dana Abdallah",
    'website': "https://www.prosys.com",
    'category': 'Field Service',
    'version': '0.1',
    'depends': ['base', 'project', 'industry_fsm'],
    'data': [
        'views/task_signature_views.xml',
    ],
}
