import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_theme.dart';
import '../../logic/session_cubit.dart';
import '../../../../core/di/odoo_cubit.dart';
import '../../../../core/helpers/db_helper.dart';
import '../../../dashboard/ui/screens/dashboard_screen.dart';

const _kDefaultUrl =
    'https://odooprosys-alqased-main-27173048.dev.odoo.com/odoo';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _urlCtrl   = TextEditingController(text: _kDefaultUrl);
  final _emailCtrl = TextEditingController();
  final _passCtrl  = TextEditingController();

  bool    _obscure  = true;
  bool    _loading  = false;
  String? _errorMsg;
  String  _status   = '';

  @override
  void dispose() {
    _urlCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final url   = _urlCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final pass  = _passCtrl.text;

    if (url.isEmpty || email.isEmpty || pass.isEmpty) {
      setState(() => _errorMsg = 'Please fill in all fields.');
      return;
    }
    final parsedUri =
    Uri.tryParse(url.startsWith('http') ? url : 'https://$url');
    if (parsedUri == null || parsedUri.host.isEmpty) {
      setState(() =>
      _errorMsg = 'Invalid URL. Example: https://yourcompany.odoo.com');
      return;
    }

    setState(() {
      _errorMsg = null;
      _loading  = true;
      _status   = 'Connecting to server...';
    });

    try {
      final odoo    = context.read<OdooCubit>();
      final session = context.read<SessionCubit>();

      await odoo.initAndAuth(serverUrl: url, login: email, password: pass);
      if (!mounted) return;

      setState(() => _status = 'Saving session...');
      await session.saveSession(
        serverUrl: url, odooLogin: email, odooPass: pass,
        name: email.split('@').first, email: email,
      );
      await DBHelper.registerUser(
          name: email.split('@').first,
          email: email,
          password: pass,
          serverUrl: url);
      if (!mounted) return;
      Navigator.pushReplacement(context,
          MaterialPageRoute(builder: (_) => const DashboardScreen()));
    } catch (e) {
      setState(() {
        _errorMsg = e.toString().replaceAll('OdooException: ', '');
        _loading  = false;
        _status   = '';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 48),

                // ── Logo + Title ─────────────────────────────────────────
                Center(
                  child: Column(
                    children: [
                      Container(
                        width: 96, height: 96,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.10),
                              blurRadius: 20,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: Image.asset(
                            'assets/app_icon.png',
                            width: 96, height: 96,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Maintenance Pro',
                        style: GoogleFonts.inter(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF111827),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Field Service Management',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: const Color(0xFF9CA3AF),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 40),

                // ── Card: Fields + Button + Forgot ───────────────────────
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFE5E7EB)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [

                      // URL
                      _label('URL'),
                      const SizedBox(height: 8),
                      _inputField(
                        ctrl: _urlCtrl,
                        hint: 'https://example.com',
                        icon: Icons.link_rounded,
                        kb: TextInputType.url,
                      ),
                      const SizedBox(height: 16),

                      // USER
                      _label('USER'),
                      const SizedBox(height: 8),
                      _inputField(
                        ctrl: _emailCtrl,
                        hint: 'Username',
                        icon: Icons.person_outline_rounded,
                      ),
                      const SizedBox(height: 16),

                      // PASS
                      _label('PASS'),
                      const SizedBox(height: 8),
                      _passwordField(),

                      // Status
                      if (_loading && _status.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Row(children: [
                          SizedBox(
                            width: 13, height: 13,
                            child: CircularProgressIndicator(
                                color: AppTheme.primary, strokeWidth: 2),
                          ),
                          const SizedBox(width: 10),
                          Text(_status,
                              style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: const Color(0xFF9CA3AF))),
                        ]),
                      ],

                      // Error
                      if (_errorMsg != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: AppTheme.error.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                                color: AppTheme.error.withOpacity(0.35)),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.error_outline,
                                  color: AppTheme.error, size: 18),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(_errorMsg!,
                                    style: GoogleFonts.inter(
                                        fontSize: 12,
                                        color: AppTheme.error,
                                        fontWeight: FontWeight.w500,
                                        height: 1.5)),
                              ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 24),

                      // LOGIN Button
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: ElevatedButton(
                          onPressed: _loading ? null : _login,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primary,
                            foregroundColor: Colors.white,
                            disabledBackgroundColor:
                            AppTheme.primary.withOpacity(0.6),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                            elevation: 0,
                          ),
                          child: _loading
                              ? const SizedBox(
                              width: 22, height: 22,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2.5))
                              : Text(
                            'LOGIN',
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 2.5,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 12),

                      // Forgot password
                      Center(
                        child: TextButton(
                          onPressed: () {},
                          child: Text(
                            'Forgot your password?',
                            style: GoogleFonts.inter(
                                fontSize: 13,
                                color: const Color(0xFF9CA3AF),
                                fontWeight: FontWeight.w500),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  Widget _label(String text) => Text(
    text,
    style: GoogleFonts.inter(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      color: const Color(0xFF374151),
      letterSpacing: 0.8,
    ),
  );

  Widget _inputField({
    required TextEditingController ctrl,
    required String hint,
    required IconData icon,
    TextInputType kb = TextInputType.text,
  }) {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(children: [
        const SizedBox(width: 14),
        Icon(icon, size: 18, color: const Color(0xFFAEB3BB)),
        const SizedBox(width: 10),
        Expanded(
          child: TextField(
            controller: ctrl,
            keyboardType: kb,
            style: GoogleFonts.inter(
                fontSize: 14, color: const Color(0xFF111827)),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: GoogleFonts.inter(
                  color: const Color(0xFFAEB3BB), fontSize: 13),
              border: InputBorder.none,
              isDense: true,
            ),
          ),
        ),
      ]),
    );
  }

  Widget _passwordField() {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(children: [
        const SizedBox(width: 14),
        const Icon(Icons.lock_outline_rounded,
            size: 18, color: Color(0xFFAEB3BB)),
        const SizedBox(width: 10),
        Expanded(
          child: TextField(
            controller: _passCtrl,
            obscureText: _obscure,
            style: GoogleFonts.inter(
                fontSize: 14, color: const Color(0xFF111827)),
            decoration: InputDecoration(
              hintText: '••••••••',
              hintStyle: GoogleFonts.inter(
                  color: const Color(0xFFAEB3BB), fontSize: 14),
              border: InputBorder.none,
              isDense: true,
            ),
          ),
        ),
        IconButton(
          icon: Icon(
            _obscure
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
            color: const Color(0xFFAEB3BB),
            size: 20,
          ),
          onPressed: () => setState(() => _obscure = !_obscure),
        ),
      ]),
    );
  }
}