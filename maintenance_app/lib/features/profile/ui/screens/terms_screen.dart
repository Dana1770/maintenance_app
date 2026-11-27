import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/shared_widgets/app_nav_bar.dart';
import '../../../auth/logic/language_cubit.dart';

class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<LanguageCubit>();
    final isAr = lang.state.locale.languageCode == 'ar';

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F6FA),
        appBar: AppNavBar(
          title: isAr ? 'الشروط والأحكام' : 'Terms & Conditions',
          backgroundColor: const Color(0xFFF5F6FA),
        ),
        body: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [

                // ── Hero Header ──────────────────────────────────────────
                _heroHeader(isAr),
                const SizedBox(height: 20),

                // ── Introduction ─────────────────────────────────────────
                _introCard(isAr),
                const SizedBox(height: 20),

                // ── Sections ─────────────────────────────────────────────
                _section(
                  number: 1,
                  titleEn: 'Definitions',
                  titleAr: 'التعريفات',
                  icon: Icons.menu_book_outlined,
                  color: const Color(0xFF3B82F6),
                  isAr: isAr,
                  child: _definitionsList(isAr),
                ),
                _section(
                  number: 2,
                  titleEn: 'Scope of Services',
                  titleAr: 'نطاق الخدمات',
                  icon: Icons.apps_rounded,
                  color: const Color(0xFF10B981),
                  isAr: isAr,
                  child: _numberedList([
                    isAr ? 'توفر منصة سُداد أدوات لإدارة الموارد البشرية والرواتب.' : 'Sudad provides HR management and payroll tools.',
                    isAr ? 'توفر منصة رُتَّب أدوات لإدارة مهام المندوبين والتوصيل.' : 'Rotab provides delegate and delivery task management.',
                    isAr ? 'يُقدّم موقع Prosys خدمات المعلومات والدعم الفني.' : 'Prosys website provides informational and support services.',
                    isAr ? 'يحق للمزوّد تحسين الخدمات أو تعديلها دون المساس بوظائفها الأساسية.' : 'Provider may improve or modify the services without affecting core functionality.',
                  ]),
                ),
                _section(
                  number: 3,
                  titleEn: 'Eligibility',
                  titleAr: 'الأهلية',
                  icon: Icons.verified_user_outlined,
                  color: const Color(0xFF8B5CF6),
                  isAr: isAr,
                  child: _numberedList([
                    isAr ? 'يجب أن يكون المستخدمون ممثلين معتمدين للشركة.' : 'Users must be authorized company representatives.',
                    isAr ? 'لا يجوز استخدام الخدمات في أنشطة غير مشروعة أو بما يخالف نظام المملكة العربية السعودية.' : 'Services may not be used for illegal activities or in violation of Saudi law.',
                    isAr ? 'يُحظر إساءة الاستخدام أو محاولات الاختراق أو الوصول غير المصرح به.' : 'Misuse, hacking attempts, or unauthorized access are strictly prohibited.',
                  ]),
                ),
                _section(
                  number: 4,
                  titleEn: 'Accounts & Access',
                  titleAr: 'الحسابات والوصول',
                  icon: Icons.manage_accounts_outlined,
                  color: const Color(0xFFF59E0B),
                  isAr: isAr,
                  child: _numberedList([
                    isAr ? 'العميل مسؤول عن إدارة المستخدمين والصلاحيات.' : 'Client is responsible for managing Users and permissions.',
                    isAr ? 'لا يجوز مشاركة بيانات الدخول مع أطراف غير مصرح لها.' : 'Login credentials may not be shared with unauthorized parties.',
                    isAr ? 'لا يتحمل المزوّد المسؤولية عن الأضرار الناجمة عن إساءة استخدام بيانات الاعتماد.' : 'Provider is not responsible for damages resulting from credential misuse.',
                  ]),
                ),
                _section(
                  number: 5,
                  titleEn: 'Fees & Payment',
                  titleAr: 'الرسوم والدفع',
                  icon: Icons.credit_card_outlined,
                  color: const Color(0xFF06B6D4),
                  isAr: isAr,
                  child: _numberedList([
                    isAr ? 'تُحصَّل رسوم الخدمات شهريًا أو سنويًا.' : 'Services are billed monthly or annually.',
                    isAr ? 'يجب على العميل سداد جميع الرسوم في مواعيدها.' : 'Client must pay all fees on time.',
                    isAr ? 'يحق للمزوّد تعليق الوصول في حالة عدم السداد.' : 'Provider may suspend access for non-payment.',
                    isAr ? 'الرسوم غير قابلة للاسترداد إلا إذا نُصّ على خلاف ذلك في العقد.' : 'Fees are non-refundable unless stated otherwise in the contract.',
                  ]),
                ),
                _section(
                  number: 6,
                  titleEn: 'Data & Confidentiality',
                  titleAr: 'البيانات والسرية',
                  icon: Icons.lock_outline_rounded,
                  color: const Color(0xFFEC4899),
                  isAr: isAr,
                  child: _numberedList([
                    isAr ? 'تبقى جميع بيانات العميل ملكًا حصريًا له.' : 'All Client data remains the exclusive property of the Client.',
                    isAr ? 'يعالج المزوّد البيانات نيابةً عن العميل وفقًا لنظام حماية البيانات الشخصية (PDPL).' : 'The Provider processes data on behalf of the Client under PDPL.',
                    isAr ? 'يلتزم المزوّد بالسرية التامة ولا يشارك البيانات إلا بما تقتضيه المتطلبات القانونية.' : 'Provider maintains strict confidentiality and does not share data except as legally required.',
                    isAr ? 'العميل مسؤول عن الحصول على موافقة الموظفين والمندوبين.' : 'Client is responsible for obtaining consent from employees and delegates.',
                  ]),
                ),
                _section(
                  number: 7,
                  titleEn: 'Intellectual Property',
                  titleAr: 'الملكية الفكرية',
                  icon: Icons.copyright_outlined,
                  color: const Color(0xFF7C3AED),
                  isAr: isAr,
                  child: _numberedList([
                    isAr ? 'جميع الحقوق المتعلقة بسُداد ورُتَّب و Prosys مملوكة للمزوّد.' : 'All rights to Sudd, Rotab, and Prosys remain owned by the Provider.',
                    isAr ? 'لا يُسمح بالنسخ أو إعادة البيع أو التوزيع دون إذن.' : 'No copying, reselling, or distribution is allowed without permission.',
                    isAr ? 'يحصل العميل على ترخيص غير حصري لاستخدام الخدمة.' : 'Client receives a non-exclusive license to use the service.',
                  ]),
                ),
                _section(
                  number: 8,
                  titleEn: 'Limitation of Liability',
                  titleAr: 'حدود المسؤولية',
                  icon: Icons.balance_outlined,
                  color: const Color(0xFFEF4444),
                  isAr: isAr,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _bodyText(isAr
                          ? 'تُقدَّم الخدمات "كما هي" و"كما هي متاحة". لا يتحمل المزوّد المسؤولية عن:'
                          : 'Services are provided "as-is" and "as available." Provider is not liable for:'),
                      const SizedBox(height: 10),
                      _bulletList(isAr ? [
                        'البيانات المُدخلة بشكل خاطئ من قِبل العميل',
                        'إساءة الاستخدام أو الوصول غير المصرح به',
                        'انقطاع الإنترنت أو أعطال الأطراف الثالثة',
                        'فقدان البيانات بسبب أخطاء العميل',
                      ] : [
                        'Data entered incorrectly by the Client',
                        'Misuse or unauthorized access',
                        'Internet outages or third-party failures',
                        'Data loss due to client-side errors',
                      ]),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444).withOpacity(0.06),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFEF4444).withOpacity(0.2)),
                        ),
                        child: Row(children: [
                          const Icon(Icons.info_outline, size: 16, color: Color(0xFFEF4444)),
                          const SizedBox(width: 8),
                          Expanded(child: _bodyText(isAr
                              ? 'الحد الأقصى للمسؤولية يقتصر على رسوم اشتراك الشهر الأخير.'
                              : 'Maximum liability is limited to the last month\'s subscription fees.')),
                        ]),
                      ),
                    ],
                  ),
                ),
                _section(
                  number: 9,
                  titleEn: 'Technical Support',
                  titleAr: 'الدعم الفني',
                  icon: Icons.support_agent_outlined,
                  color: const Color(0xFF64748B),
                  isAr: isAr,
                  child: _numberedList([
                    isAr ? 'يُقدَّم الدعم عبر البريد الإلكتروني والدردشة.' : 'Support is provided via email and chat.',
                    isAr ? 'التطوير المخصص مستثنى ما لم يُتعاقد عليه بشكل منفصل.' : 'Custom development is excluded unless separately contracted.',
                    isAr ? 'يحق للمزوّد تحديد ساعات الدعم.' : 'Provider may specify support hours.',
                  ]),
                ),
                _section(
                  number: 10,
                  titleEn: 'Termination',
                  titleAr: 'إنهاء الخدمة',
                  icon: Icons.cancel_outlined,
                  color: const Color(0xFFFF6B35),
                  isAr: isAr,
                  child: _numberedList([
                    isAr ? 'يحق لأي من الطرفين إنهاء العقد بإشعار خطي مسبق.' : 'Either party may terminate with prior written notice.',
                    isAr ? 'يحق للعميل طلب تصدير بياناته خلال 30 يومًا من الإنهاء.' : 'Client may request a data export within 30 days after termination.',
                    isAr ? 'يحق للمزوّد حذف البيانات بعد ذلك.' : 'Provider may delete the data afterward.',
                  ]),
                ),
                _section(
                  number: 11,
                  titleEn: 'Amendments',
                  titleAr: 'التعديلات',
                  icon: Icons.edit_note_rounded,
                  color: const Color(0xFF0EA5E9),
                  isAr: isAr,
                  child: _bodyText(isAr
                      ? 'يحق للمزوّد تحديث هذه الشروط، وسيتم إخطار العملاء بالتغييرات الجوهرية.'
                      : 'Provider may update these Terms, and Clients will be notified of major changes.'),
                ),
                _section(
                  number: 12,
                  titleEn: 'Governing Law',
                  titleAr: 'القانون الحاكم',
                  icon: Icons.gavel_outlined,
                  color: const Color(0xFF7C3AED),
                  isAr: isAr,
                  child: _bodyText(isAr
                      ? 'تخضع هذه الشروط لأنظمة المملكة العربية السعودية.'
                      : 'These Terms are governed by the laws of the Kingdom of Saudi Arabia.'),
                ),

                const SizedBox(height: 8),

                // ── Contact Card ─────────────────────────────────────────
                _contactCard(isAr),
                const SizedBox(height: 30),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  //  Hero Header
  // ─────────────────────────────────────────────────────────────────────────
  Widget _heroHeader(bool isAr) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1A1A2E), Color(0xFF0F3460)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(children: [
        // Logo / icon
        Container(
          width: 70, height: 70,
          decoration: BoxDecoration(
            color: AppTheme.primary.withOpacity(0.15),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.primary.withOpacity(0.35), width: 1.5),
          ),
          child: const Icon(Icons.gavel_rounded, size: 34, color: AppTheme.primary),
        ),
        const SizedBox(height: 14),
        Text(
          isAr ? 'الشروط والأحكام' : 'TERMS & CONDITIONS',
          style: GoogleFonts.inter(fontSize: 19, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 0.5),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 6),
        Text(
          isAr ? 'الشروط والأحكام في شركة بروسيس للتكنولوجيا' : 'Terms and Conditions at Process Technology',
          style: GoogleFonts.inter(fontSize: 12, color: Colors.white60, height: 1.4),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 14),
        // Badges row
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            _badge(Icons.location_on_outlined, isAr ? 'المملكة العربية السعودية' : 'Saudi Arabia'),
            _badge(Icons.shield_outlined, isAr ? 'نظام PDPL' : 'PDPL Compliant'),
            _badge(Icons.update_rounded, isAr ? 'مايو ٢٠٢٥' : 'May 2025'),
          ],
        ),
      ]),
    );
  }

  Widget _badge(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.primary.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.primary.withOpacity(0.3)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 12, color: AppTheme.primary),
        const SizedBox(width: 4),
        Text(label, style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.primary)),
      ]),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  //  Introduction Card
  // ─────────────────────────────────────────────────────────────────────────
  Widget _introCard(bool isAr) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFFE0B2)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.info_outline_rounded, color: AppTheme.primary, size: 20),
          const SizedBox(width: 8),
          Text(isAr ? 'مقدمة' : 'Introduction',
            style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w800, color: const Color(0xFF1A1A2E))),
        ]),
        const SizedBox(height: 10),
        Text(
          isAr
              ? 'تشكّل هذه الشروط والأحكام اتفاقية ملزمة قانونيًا بين Prosys ("المزوّد") والعميل ("الشركة" أو "المستخدم") عند الوصول إلى موقع prosys-sa.com أو تطبيق سُداد للموارد البشرية أو تطبيق رُتَّب أو استخدامها. باستخدام هذه الخدمات، فإنك تقبل هذه الشروط قبولًا كاملًا.'
              : 'These Terms & Conditions constitute a legally binding agreement between Prosys ("Provider") and the Client ("Company" or "User") when accessing or using the website prosys-sa.com, the Sudad HR application, or the Rotab application. By using these services, you fully accept these Terms.',
          style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF4B5563), height: 1.65),
        ),
      ]),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  //  Section Card (Expandable)
  // ─────────────────────────────────────────────────────────────────────────
  Widget _section({
    required int number,
    required String titleEn,
    required String titleAr,
    required IconData icon,
    required Color color,
    required bool isAr,
    required Widget child,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Theme(
        data: ThemeData(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          collapsedShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          leading: Container(
            width: 44, height: 44,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, size: 21, color: color),
          ),
          title: Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                number.toString().padLeft(2, '0'),
                style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w800, color: color),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                isAr ? titleAr : titleEn,
                style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w700, color: const Color(0xFF1A1A2E)),
              ),
            ),
          ]),
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF9FAFB),
                borderRadius: BorderRadius.circular(10),
              ),
              child: child,
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  //  Definitions (key: value)
  // ─────────────────────────────────────────────────────────────────────────
  Widget _definitionsList(bool isAr) {
    final defs = isAr ? [
      ('المزوّد', 'شركة Prosys، مالكة جميع الخدمات.'),
      ('العميل', 'الشركة المشتركة في سُداد أو رُتَّب.'),
      ('المستخدم', 'أي فرد مصرح له باستخدام الخدمات نيابةً عن العميل.'),
      ('الخدمات', 'الموقع الإلكتروني وتطبيق سُداد وتطبيق رُتَّب وجميع الحلول ذات الصلة.'),
      ('المحتوى', 'أي بيانات أو ملفات يرفعها العميل أو المستخدمون.'),
      ('الاشتراك', 'خطة الخدمة المدفوعة التي يختارها العميل.'),
    ] : [
      ('Provider', 'Prosys, the owner of all services.'),
      ('Client', 'The company subscribing to Sudd or Rotab.'),
      ('User', 'Any authorized individual using the services on behalf of the Client.'),
      ('Services', 'The website, Sudd app, Rotab app, and all related solutions.'),
      ('Content', 'Any data or files uploaded by the Client or Users.'),
      ('Subscription', 'The paid service plan chosen by the Client.'),
    ];
    return Column(
      children: defs.map((d) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            margin: const EdgeInsets.only(top: 4),
            width: 6, height: 6,
            decoration: const BoxDecoration(color: Color(0xFF3B82F6), shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF4B5563), height: 1.55),
                children: [
                  TextSpan(text: '${d.$1}: ',
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF1A1A2E))),
                  TextSpan(text: d.$2),
                ],
              ),
            ),
          ),
        ]),
      )).toList(),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  //  Numbered list  1. 2. 3. …
  // ─────────────────────────────────────────────────────────────────────────
  Widget _numberedList(List<String> items) {
    return Column(
      children: items.asMap().entries.map((e) => Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 22, height: 22,
            decoration: BoxDecoration(
              color: const Color(0xFFE5E7EB),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Center(
              child: Text('${e.key + 1}',
                style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: const Color(0xFF6B7280))),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(e.value,
              style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF4B5563), height: 1.55)),
          ),
        ]),
      )).toList(),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  //  Bullet list  → item
  // ─────────────────────────────────────────────────────────────────────────
  Widget _bulletList(List<String> items) {
    return Column(
      children: items.map((item) => Padding(
        padding: const EdgeInsets.only(bottom: 7),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(
            padding: EdgeInsets.only(top: 5),
            child: Icon(Icons.arrow_right_rounded, size: 16, color: Color(0xFFEF4444)),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(item,
              style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF4B5563), height: 1.55)),
          ),
        ]),
      )).toList(),
    );
  }

  Widget _bodyText(String text) =>
    Text(text, style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF4B5563), height: 1.65));

  // ─────────────────────────────────────────────────────────────────────────
  //  Contact Card
  // ─────────────────────────────────────────────────────────────────────────
  Widget _contactCard(bool isAr) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 3))],
      ),
      child: Column(children: [
        Container(
          width: 50, height: 50,
          decoration: BoxDecoration(
            color: AppTheme.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(15),
          ),
          child: const Icon(Icons.contact_support_outlined, color: AppTheme.primary, size: 26),
        ),
        const SizedBox(height: 12),
        Text(isAr ? 'معلومات التواصل' : 'Contact Information',
          style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800, color: const Color(0xFF1A1A2E))),
        const SizedBox(height: 14),
        _contactRow(Icons.email_outlined, isAr ? 'البريد الإلكتروني' : 'Email', 'support@prosys-sa.com'),
        const SizedBox(height: 8),
        _contactRow(Icons.language_rounded, isAr ? 'الموقع الإلكتروني' : 'Website', 'prosys-sa.com'),
      ]),
    );
  }

  Widget _contactRow(IconData icon, String label, String value) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(children: [
        Icon(icon, size: 18, color: AppTheme.primary),
        const SizedBox(width: 10),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label,
            style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF9CA3AF), fontWeight: FontWeight.w500)),
          Text(value,
            style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF1A1A2E), fontWeight: FontWeight.w600)),
        ]),
      ]),
    );
  }
}
