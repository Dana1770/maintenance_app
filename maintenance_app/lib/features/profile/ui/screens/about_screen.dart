import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/shared_widgets/app_nav_bar.dart';
import '../../../../core/shared_widgets/app_widgets.dart';
import '../../../auth/logic/language_cubit.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<LanguageCubit>();
    final isAr = lang.state.locale.languageCode == 'ar';
    final l    = AppLocalizations.of(context);

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: AppTheme.background,
        appBar: AppNavBar(title: l.t('about_app'), backgroundColor: AppTheme.background),
        body: SafeArea(
          top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _HeroCard(isAr: isAr),
            const SizedBox(height: 24),

            SectionTitle(title: isAr ? 'ما هو التطبيق؟' : 'What is this App?', icon: Icons.apps_rounded),
            const SizedBox(height: 10),
            AppCard(child: Text(
              isAr ? 'تطبيق إدارة الصيانة هو منصة متكاملة مصممة خصيصاً لفرق الصيانة الميدانية، تتيح لهم متابعة مهامهم اليومية، وإدارة طلبات الصيانة الدورية والطارئة، والتواصل الفعّال مع العملاء — كل ذلك من مكان واحد.'
                   : 'The Maintenance Management App is a comprehensive platform built specifically for field maintenance teams. It allows technicians to track their daily tasks, manage periodic and emergency maintenance requests, and communicate effectively with clients — all from a single place.',
              style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textGrey, height: 1.7))),
            const SizedBox(height: 20),

            SectionTitle(title: isAr ? 'المميزات الرئيسية' : 'Key Features', icon: Icons.star_outline_rounded),
            const SizedBox(height: 10),
            ..._features(isAr).map((f) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: FeatureCard(icon: f.icon, color: f.color, title: f.title, desc: f.desc))),
            const SizedBox(height: 20),

            SectionTitle(title: isAr ? 'لماذا هذا التطبيق مهم؟' : 'Why Does This App Matter?', icon: Icons.lightbulb_outline_rounded),
            const SizedBox(height: 10),
            AppCard(child: Column(children: _importancePoints(isAr).map((p) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.$1, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.$2, style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.textDark)),
                  const SizedBox(height: 3),
                  Text(p.$3, style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textGrey, height: 1.5)),
                ])),
              ]))).toList())),
            const SizedBox(height: 20),

            SectionTitle(title: isAr ? 'التكامل مع Odoo' : 'Odoo Integration', icon: Icons.cloud_sync_outlined),
            const SizedBox(height: 10),
            AppCard(child: Text(
              isAr ? 'يعمل التطبيق بالتزامن الكامل مع نظام Odoo ERP، مما يضمن أن جميع البيانات — من المهام إلى العملاء وقطع الغيار — محدّثة في الوقت الفعلي دون الحاجة لأي إدخال يدوي مزدوج.'
                   : 'The app works in full synchronization with the Odoo ERP system, ensuring that all data — from tasks to clients and spare parts — is updated in real time without any need for duplicate manual entry.',
              style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textGrey, height: 1.7))),
            const SizedBox(height: 20),

            _VersionCard(isAr: isAr),
            const SizedBox(height: 28),
          ]),
        ),
      ),
      ),
    );
  }

  List<({IconData icon, Color color, String title, String desc})> _features(bool isAr) => [
    (icon: Icons.assignment_outlined,  color: const Color(0xFF3B82F6), title: isAr ? 'إدارة المهام'        : 'Task Management',        desc: isAr ? 'تابع جميع مهامك اليومية في مكان واحد، مع تفاصيل كاملة لكل طلب صيانة وحالته.'                                          : 'Track all your daily tasks in one place, with full details for each maintenance request and its status.'),
    (icon: Icons.warning_amber_outlined,color: const Color(0xFFEF4444), title: isAr ? 'الصيانة الطارئة'    : 'Emergency Maintenance',  desc: isAr ? 'استجب بسرعة لطلبات الصيانة الطارئة، مع إشعارات فورية وأولوية عالية.'                                             : 'Respond quickly to emergency maintenance requests with instant alerts and high-priority handling.'),
    (icon: Icons.loop_outlined,         color: const Color(0xFF10B981), title: isAr ? 'الصيانة الدورية'    : 'Periodic Maintenance',   desc: isAr ? 'جدول زياراتك الدورية بكفاءة وتأكد من عدم فوات أي موعد صيانة مقرر.'                                              : 'Schedule your periodic visits efficiently and ensure no planned maintenance appointment is missed.'),
    (icon: Icons.people_outline,        color: const Color(0xFF8B5CF6), title: isAr ? 'إدارة العملاء'      : 'Customer Management',    desc: isAr ? 'احتفظ بسجل كامل لكل عميل، بما يشمل موقعه وسجل مهامه وتفاصيل التواصل.'                                           : 'Keep a complete record of every client, including their location, task history, and contact details.'),
    (icon: Icons.handyman_outlined,     color: const Color(0xFFF59E0B), title: isAr ? 'قطع الغيار'         : 'Spare Parts',            desc: isAr ? 'تصفّح قطع الغيار المتاحة وأضفها مباشرة إلى طلبات الصيانة بسهولة تامة.'                                          : 'Browse available spare parts and add them directly to maintenance orders with ease.'),
    (icon: Icons.draw_outlined,         color: const Color(0xFF06B6D4), title: isAr ? 'التوقيع الرقمي'    : 'Digital Signature',      desc: isAr ? 'احصل على توقيع العميل رقمياً عند إتمام كل مهمة، لضمان الشفافية والتوثيق.'                                        : 'Capture the client\'s digital signature upon task completion, ensuring transparency and documentation.'),
    (icon: Icons.timer_outlined,        color: const Color(0xFFEC4899), title: isAr ? 'تتبع وقت العمل'    : 'Work Timer',             desc: isAr ? 'سجّل وقت بدء وانتهاء كل مهمة تلقائياً لضبط إنتاجيتك ومتابعة أداء الفريق.'                                       : 'Automatically log the start and end time of each task to track your productivity and team performance.'),
  ];

  List<(String, String, String)> _importancePoints(bool isAr) => [
    ('⚡', isAr ? 'توفير الوقت'      : 'Saves Time',                isAr ? 'يقلّل من الوقت الضائع في التنسيق اليدوي بين الفريق والإدارة.'                                  : 'Reduces time wasted on manual coordination between the team and management.'),
    ('📊', isAr ? 'دقة البيانات'     : 'Data Accuracy',             isAr ? 'يضمن أن كل المعلومات موثّقة ودقيقة في الوقت الفعلي.'                                          : 'Ensures all information is documented and accurate in real time.'),
    ('🤝', isAr ? 'رضا العملاء'      : 'Customer Satisfaction',     isAr ? 'يرفع مستوى الخدمة المقدمة للعملاء من خلال الاستجابة السريعة والمنظمة.'                        : 'Raises service quality through fast, organized response to client needs.'),
    ('📈', isAr ? 'تحسين الأداء'     : 'Performance Improvement',   isAr ? 'يمكّن الإدارة من متابعة أداء الفريق واتخاذ قرارات مبنية على بيانات حقيقية.'                   : 'Enables management to monitor team performance and make data-driven decisions.'),
  ];
}

class _HeroCard extends StatelessWidget {
  final bool isAr;
  const _HeroCard({required this.isAr});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
          colors: [Color(0xFFFF9800), Color(0xFFFFB74D)],
          begin: Alignment.topLeft, end: Alignment.bottomRight),
      borderRadius: BorderRadius.circular(24),
      boxShadow: [BoxShadow(color: AppTheme.primary.withValues(alpha: 0.35), blurRadius: 20, offset: const Offset(0, 8))],
    ),
    child: Column(children: [
      Container(width: 80, height: 80,
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(22)),
        child: const Icon(Icons.build_circle_outlined, size: 44, color: Colors.white)),
      const SizedBox(height: 16),
      Text(isAr ? 'تطبيق إدارة الصيانة' : 'Maintenance Manager',
          style: GoogleFonts.inter(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white),
          textAlign: TextAlign.center),
      const SizedBox(height: 8),
      Text(isAr ? 'الحل الذكي لإدارة فرق الصيانة الميدانية' : 'The smart solution for field maintenance teams',
          style: GoogleFonts.inter(fontSize: 14, color: Colors.white.withValues(alpha: 0.9)),
          textAlign: TextAlign.center),
    ]),
  );
}

class _VersionCard extends StatelessWidget {
  final bool isAr;
  const _VersionCard({required this.isAr});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 18),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF8E1),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppTheme.primaryLight, width: 1),
    ),
    child: Row(children: [
      Container(width: 44, height: 44,
        decoration: BoxDecoration(color: AppTheme.primaryLight, borderRadius: BorderRadius.circular(12)),
        child: const Icon(Icons.info_outline, size: 22, color: AppTheme.primary)),
      const SizedBox(width: 14),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(isAr ? 'الإصدار الحالي' : 'Current Version',
            style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textGrey, fontWeight: FontWeight.w600)),
        const SizedBox(height: 3),
        Text('v1.0.0', style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textDark)),
        Text(isAr ? 'تم التطوير بواسطة Prosys © 2026' : 'Developed by Prosys © 2026',
            style: GoogleFonts.inter(fontSize: 12, color: AppTheme.primary, fontWeight: FontWeight.w600)),
      ]),
    ]),
  );
}
