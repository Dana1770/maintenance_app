{
    'name': 'Field Service Task Type',
    'version': '18.0.1.0.9',
    'category': 'Field Services',
    'depends': ['industry_fsm', 'industry_fsm_report', 'hr_timesheet', 'base', 'contacts', 'web','project','supply_installation_elevator'],
    'data': [
        'security/ir.model.access.csv',
        'views/fs_task_type_views.xml',
        'views/project_task_views.xml',
    ],
    'assets': {
        'web.assets_backend': [
            'fs_task_type/static/src/js/timesheet_seconds_widget.js',
        ],
    },
    'installable': True,
    'auto_install': False,
    'license': 'LGPL-3',
}
