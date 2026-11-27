import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../auth/logic/language_cubit.dart';
import '../../../auth/logic/session_cubit.dart';
import '../../../../core/di/odoo_cubit.dart';
import '../../../../core/l10n/app_localizations.dart';
import 'package:url_launcher/url_launcher.dart';
import './about_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _isEditing = false;
  late TextEditingController _nameCtrl;
  late TextEditingController _phoneCtrl;

  @override
  void initState() {
    super.initState();
    final s = context.read<SessionCubit>();
    _nameCtrl  = TextEditingController(text: s.name);
    _phoneCtrl = TextEditingController(text: s.phone);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picked = await ImagePicker()
        .pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (picked == null || !mounted) return;

    final session = context.read<SessionCubit>();
    final l = AppLocalizations.of(context);

    await session.updateProfile(
      newName     : session.name,
      newPhone    : session.phone,
      newPhotoPath: picked.path,
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(l.t('photo_saved'),
          style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
      backgroundColor: AppTheme.success,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  Future<void> _save() async {
    final l = AppLocalizations.of(context);
    final session = context.read<SessionCubit>();

    final error = await session.updateProfile(
      newName     : _nameCtrl.text.trim(),
      newPhone    : _phoneCtrl.text.trim(),
      newPhotoPath: session.photoPath,
    );

    if (!mounted) return;
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error, style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
        backgroundColor: AppTheme.error,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ));
    } else {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(l.t('profile_updated'),
            style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
        backgroundColor: AppTheme.success,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l       = AppLocalizations.of(context);
    final session = context.watch<SessionCubit>();
    final lang    = context.watch<LanguageCubit>();



    // Avatar widget
    Widget avatarInner;
    if (session.photoPath.isNotEmpty && File(session.photoPath).existsSync()) {
      avatarInner = Image.file(File(session.photoPath), fit: BoxFit.cover);
    } else {
      avatarInner = Container(
        color: const Color(0xFFFFE0B2),
        child: const Icon(Icons.person, size: 52, color: Color(0xFFFF9800)),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF5F6FA),
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Text(
          l.t('profile'),
          style: GoogleFonts.inter(
              fontSize: 18, fontWeight: FontWeight.w700, color: const Color(0xFF1A1A2E)),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.save_outlined, color: Color(0xFF1A1A2E)),
            onPressed: _save,
          ),
        ],
      ),
      body: SafeArea(
          top: false,
        child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            // ── Avatar ───────────────────────────────────────────────────
            Center(
              child: Stack(
                children: [
                  Container(
                    width: 100, height: 100,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFFFF9800), width: 3),
                    ),
                    child: ClipOval(child: avatarInner),
                  ),
                  Positioned(
                    bottom: 0, right: 0,
                    child: GestureDetector(
                      onTap: _pickImage,
                      child: Container(
                        width: 28, height: 28,
                        decoration: const BoxDecoration(
                            color: AppTheme.primary, shape: BoxShape.circle),
                        child: const Icon(Icons.camera_alt, size: 14, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // ── Name ─────────────────────────────────────────────────────
            Center(
              child: SizedBox(
                width: 220,
                child: TextField(
                  controller: _nameCtrl,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF1A1A2E)),
                  decoration: const InputDecoration(
                      isDense: true, contentPadding: EdgeInsets.zero, border: InputBorder.none),
                ),
              )
            ),
            const SizedBox(height: 4),
            Center(
              child: Text(l.t('personal_info'),
                  style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF9CA3AF))),
            ),
            const SizedBox(height: 24),

            // ── Phone card (editable) ─────────────────────────────────────
            _infoCard(
              icon: Icons.phone_outlined,
              label: l.t('phone'),
              ctrl: _phoneCtrl,
              kb: TextInputType.phone,
            ),
            const SizedBox(height: 12),

            // ── Email card (read-only) ────────────────────────────────────
            _readonlyCard(
              icon: Icons.email_outlined,
              label: l.t('email'),
              value: session.email.isNotEmpty ? session.email : l.t('no_email_added'),
              isEmpty: session.email.isEmpty,
            ),
            const SizedBox(height: 12),

            // ── ID Code card (read-only) ──────────────────────────────────
            _readonlyCard(
              icon: Icons.badge_outlined,
              label: l.t('id_code'),
              value: session.idCode.isNotEmpty
                  ? '#${session.idCode}'
                  : l.t('no_id_code'),
              isEmpty: session.idCode.isEmpty,
            ),
            const SizedBox(height: 28),

            // ── Settings label ────────────────────────────────────────────
            Text(l.t('settings'),
                style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1A1A2E))),
            const SizedBox(height: 14),

            // ── Each settings row in its own card ─────────────────────────
            _settingsCard(
              onTap: () => _showLangPicker(context, lang, l),
              child: _row(
                icon: Icons.language_outlined,
                label: l.t('language'),
                trailing: lang.currentLanguageName,
              ),
            ),
            const SizedBox(height: 10),
            _settingsCard(
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const AboutScreen())),
              child: _row(icon: Icons.info_outline, label: l.t('about_app')),
            ),
            const SizedBox(height: 10),
            _settingsCard(
              onTap: () {
                final isAr = lang.locale.languageCode == 'ar';
                final url = isAr
                    ? 'https://www.prosys-sa.com/ar/terms-conditions'
                    : 'https://www.prosys-sa.com/en/terms-conditions';
                launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
              },
              child: _row(icon: Icons.gavel_rounded, label: l.t('terms')),
            ),

            const SizedBox(height: 32),

            const SizedBox(height: 20),
          ],
        ),
      ),
    ),
      );
  }

  // ── Editable info card — rectangular icon bg ─────────────────────────────
  Widget _infoCard({
    required IconData icon,
    required String label,
    required TextEditingController ctrl,
    TextInputType kb = TextInputType.text,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Row(children: [
        // ── Rounded-rect icon bg (مش دايرة) ──
        Container(
          width: 40, height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFFFFE0B2),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 20, color: const Color(0xFF1A1A2E)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label,
                style: GoogleFonts.inter(
                    fontSize: 10, color: const Color(0xFF9CA3AF),
                    fontWeight: FontWeight.w600, letterSpacing: 0.5)),
            const SizedBox(height: 2),
            _isEditing
                ? TextField(
                controller: ctrl, keyboardType: kb,
                style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: const Color(0xFF1A1A2E)),
                decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.zero, border: InputBorder.none))
                : Text(
                ctrl.text.isNotEmpty ? ctrl.text : AppLocalizations.of(context).t('no_phone_added'),
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: ctrl.text.isNotEmpty ? const Color(0xFF1A1A2E) : const Color(0xFF9CA3AF),
                  fontStyle: ctrl.text.isNotEmpty ? FontStyle.normal : FontStyle.italic,
                )),
        ]),
    )]),
    );
  }

  Widget _readonlyCard({required IconData icon, required String label, required String value, bool isEmpty = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Row(children: [
        Container(
          width: 40, height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFFFFE0B2),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 20, color: const Color(0xFF1A1A2E)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label,
                style: GoogleFonts.inter(
                    fontSize: 10, color: const Color(0xFF9CA3AF),
                    fontWeight: FontWeight.w600, letterSpacing: 0.5)),
            const SizedBox(height: 2),
            Text(value,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: isEmpty ? const Color(0xFF9CA3AF) : const Color(0xFF1A1A2E),
                  fontStyle: isEmpty ? FontStyle.italic : FontStyle.normal,
                )),
          ]),
        ),
      ]),
    );
  }

  Widget _settingsCard({required Widget child, VoidCallback? onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2))],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: child,
      ),
    );
  }

  Widget _row({required IconData icon, required String label, String? trailing}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(children: [
        Icon(icon, size: 22, color: const Color(0xFFFF9800)),
        const SizedBox(width: 14),
        Expanded(
          child: Text(label,
              style: GoogleFonts.inter(
                  fontSize: 14, fontWeight: FontWeight.w500, color: const Color(0xFF1A1A2E))),
        ),
        if (trailing != null) ...[
          Text(trailing, style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF9CA3AF))),
          const SizedBox(width: 6),
        ],
        const Icon(Icons.chevron_right, color: Color(0xFFD1D5DB), size: 20),
      ]),
    );
  }

  void _showLangPicker(BuildContext ctx, LanguageCubit lang, AppLocalizations l) {
    showModalBottomSheet(
      context: ctx,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 40, height: 4,
            decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(height: 20),
          Text(l.t('select_language'),
              style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700, color: const Color(0xFF1A1A2E))),
          const SizedBox(height: 16),
          ...LanguageCubit.supportedLanguages.keys.map((name) => ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(name,
                style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w500, color: const Color(0xFF1A1A2E))),
            trailing: lang.currentLanguageName == name
                ? const Icon(Icons.check_circle, color: AppTheme.primary) : null,
            onTap: () async {
              await lang.setLanguage(name);
              if (ctx.mounted) Navigator.pop(ctx);
            },
          )),
        ]),
      ),
    );
  }
}