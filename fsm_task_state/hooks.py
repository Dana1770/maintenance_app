from odoo import api, SUPERUSER_ID


def post_init_hook(env):
    """
    بيتشغل مرة واحدة بعد install الـ module.
    بيكريت الـ stages لو مش موجودة ويربطها بكل البروجكتات.
    """
    env['project.task.type']._ensure_fsm_stages()
