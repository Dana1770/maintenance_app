# -*- coding: utf-8 -*-
{
    'name': 'FSM Task State',
    'version': '1.0.0',
    'summary': 'Fixed stages (New, In Progress, Done, Finish, Cancelled) on '
               'project.task.type. Stages are protected from edit/delete.',
    'category': 'Field Service',
    'author': 'Dana Abdallah',
    'depends': ['project', 'industry_fsm'],
    'data': [
        'security/ir.model.access.csv',
        'security/ir_rules.xml',
        'data/project_task_type_data.xml',
        'data/link_stages_action.xml',
        'views/project_task_views.xml',
    ],
    'installable': True,
    'application': False,
    'auto_install': False,
    'license': 'LGPL-3',
}
