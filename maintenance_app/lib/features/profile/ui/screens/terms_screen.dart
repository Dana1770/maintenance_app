import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/shared_widgets/app_nav_bar.dart';
import '../../../../core/shared_widgets/app_widgets.dart';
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
        body: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [

              // ── Header Card ──────────────────────────────────────────────
              _headerCard(isAr),
              const SizedBox(height: 20),

              // ── Summary Box ──────────────────────────────────────────────
              _summaryCard(isAr),
              const SizedBox(height: 24),

              // ── Terms Sections ───────────────────────────────────────────
              _termSection(
                number: '01',
                title: isAr ? 'قبول الشروط' : 'Acceptance of Terms',
                icon: Icons.handshake_outlined,
                color: const Color(0xFF3B82F6),
                body: isAr
                    ? 'باستخدامك لتطبيق إدارة الصيانة، فإنك توافق على الالتزام بهذه الشروط والأحكام بشكل كامل. إذا كنت لا توافق على أي من هذه الشروط، يرجى التوقف عن استخدام التطبيق فوراً والتواصل مع المسؤول المباشر.'
                    : 'By using the Maintenance Management App, you agree to be fully bound by these Terms and Conditions. If you do not agree to any of these terms, please stop using the application immediately and contact your direct supervisor.',
              ),
              _termSection(
                number: '02',
                title: isAr ? 'الاستخدام المصرح به' : 'Authorized Use',
                icon: Icons.verified_user_outlined,
                color: const Color(0xFF10B981),
                body: isAr
                    ? 'يُسمح باستخدام هذا التطبيق حصراً للموظفين والفنيين المعتمدين التابعين للشركة. يُحظر مشاركة بيانات الدخول مع أي طرف آخر أو استخدام التطبيق لأغراض خارج نطاق العمل الرسمي. أي استخدام غير مصرح به قد يؤدي إلى إجراءات تأديبية.'
                    : 'This application is authorized for use exclusively by company-accredited employees and technicians. Sharing login credentials with any third party or using the app for purposes outside official work is strictly prohibited. Unauthorized use may lead to disciplinary action.',
              ),
              _termSection(
                number: '03',
                title: isAr ? 'سرية البيانات' : 'Data Confidentiality',
                icon: Icons.lock_outline_rounded,
                color: const Color(0xFF8B5CF6),
                body: isAr
                    ? 'جميع البيانات المتاحة من خلال التطبيق — بما في ذلك معلومات العملاء وتفاصيل المهام والبيانات التشغيلية — تُعدّ معلومات سرية خاصة بالشركة. يُمنع منعاً باتاً مشاركة هذه البيانات أو تسريبها لأي جهة خارجية تحت أي ظرف كان.'
                    : 'All data accessible through the application — including client information, task details, and operational data — is considered confidential company information. Sharing or leaking this data to any external party under any circumstances is strictly prohibited.',
              ),
              _termSection(
                number: '04',
                title: isAr ? 'دقة البيانات المُدخلة' : 'Accuracy of Entered Data',
                icon: Icons.fact_check_outlined,
                color: const Color(0xFFF59E0B),
                body: isAr
                    ? 'يتحمل المستخدم المسؤولية الكاملة عن دقة وصحة جميع البيانات التي يُدخلها في التطبيق، سواء تعلّق ذلك بتقارير المهام أو قطع الغيار أو التوقيعات أو أوقات العمل. الإدخال الخاطئ أو المتعمد للبيانات يُعدّ مخالفة صريحة لسياسة الشركة.'
                    : 'The user bears full responsibility for the accuracy and correctness of all data entered into the application, whether related to task reports, spare parts, signatures, or work hours. Incorrect or intentional false data entry is considered a clear violation of company policy.',
              ),
              _termSection(
                number: '05',
                title: isAr ? 'التوقيع الرقمي' : 'Digital Signature',
                icon: Icons.draw_outlined,
                color: const Color(0xFF06B6D4),
                body: isAr
                    ? 'يُعدّ التوقيع الرقمي المُسجَّل عبر التطبيق وثيقةً رسمية ومعتمدة قانونياً لتأكيد إتمام الخدمة. يتحمل الفني المسؤولية الكاملة عن التحقق من هوية العميل قبل أخذ توقيعه، ويُحظر تزوير أي توقيع أو الحصول عليه بطرق غير مشروعة.'
                    : 'The digital signature recorded through the application is considered an official and legally recognized document confirming service completion. The technician bears full responsibility for verifying the client\'s identity before obtaining their signature. Forgery or obtaining signatures through unlawful means is strictly prohibited.',
              ),
              _termSection(
                number: '06',
                title: isAr ? 'أمان الحساب' : 'Account Security',
                icon: Icons.security_outlined,
                color: const Color(0xFFEF4444),
                body: isAr
                    ? 'أنت المسؤول الوحيد عن حماية بيانات دخولك وسرية كلمة المرور الخاصة بك. في حالة الاشتباه بأي اختراق أو وصول غير مصرح به لحسابك، يجب الإبلاغ الفوري لقسم تقنية المعلومات واتخاذ الإجراءات اللازمة لتغيير كلمة المرور.'
                    : 'You are solely responsible for protecting your login credentials and keeping your password confidential. In case of suspected breach or unauthorized access to your account, you must immediately report to the IT department and take necessary steps to change your password.',
              ),
              _termSection(
                number: '07',
                title: isAr ? 'تحديثات الشروط' : 'Updates to Terms',
                icon: Icons.update_outlined,
                color: const Color(0xFFEC4899),
                body: isAr
                    ? 'تحتفظ الشركة بالحق الكامل في تعديل هذه الشروط والأحكام في أي وقت دون إشعار مسبق. يُعدّ استمرارك في استخدام التطبيق بعد نشر أي تعديلات موافقةً ضمنية على تلك التعديلات. يُنصح بمراجعة هذه الصفحة بصفة دورية.'
                    : 'The company reserves the full right to modify these Terms and Conditions at any time without prior notice. Your continued use of the application following the publication of any amendments constitutes implicit acceptance of those amendments. It is advised to review this page periodically.',
              ),
              const SizedBox(height: 20),

              // ── Footer ───────────────────────────────────────────────────
              _footerCard(isAr),
              const SizedBox(height: 28),
            ],
          ),
        ),
      ),
    );
  }

  // ── Header Card ────────────────────────────────────────────────────────────
  Widget _headerCard(bool isAr) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1A1A2E), Color(0xFF2D2D44)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1A1A2E).withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: AppTheme.primary.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppTheme.primary.withOpacity(0.4), width: 1.5),
            ),
            child: const Icon(Icons.gavel_rounded, size: 36, color: AppTheme.primary),
          ),
          const SizedBox(height: 16),
          Text(
            isAr ? 'الشروط والأحكام' : 'Terms & Conditions',
            style: GoogleFonts.inter(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            isAr ? 'يُرجى قراءة هذه الشروط بعناية قبل استخدام التطبيق'
                 : 'Please read these terms carefully before using the app',
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w400,
              color: Colors.white.withOpacity(0.7),
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: AppTheme.primary.withOpacity(0.15),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppTheme.primary.withOpacity(0.3)),
            ),
            child: Text(
              isAr ? 'آخر تحديث: مايو ٢٠٢٥' : 'Last updated: May 2025',
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppTheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Summary Card ───────────────────────────────────────────────────────────
  Widget _summaryCard(bool isAr) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFFE0B2), width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.tips_and_updates_outlined,
              color: AppTheme.primary, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAr ? '📋 ملخص سريع' : '📋 Quick Summary',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1A1A2E),
                  ),
                ),
                const SizedBox(height: 8),
                ...(isAr
                    ? [
                        '✅ استخدم التطبيق للأغراض الرسمية فقط',
                        '🔒 لا تشارك بياناتك أو معلومات العملاء مع أحد',
                        '✍️ تأكد من دقة كل البيانات التي تُدخلها',
                        '🛡️ أنت مسؤول عن أمان حسابك الشخصي',
                        '📝 التوقيع الرقمي وثيقة قانونية رسمية',
                      ]
                    : [
                        '✅ Use the app for official purposes only',
                        '🔒 Never share your credentials or client data',
                        '✍️ Ensure accuracy of all data you enter',
                        '🛡️ You are responsible for your account security',
                        '📝 The digital signature is a legally binding document',
                      ])
                    .map((point) => Padding(
                          padding: const EdgeInsets.only(bottom: 5),
                          child: Text(
                            point,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              color: const Color(0xFF4B5563),
                              height: 1.5,
                            ),
                          ),
                        ))
                    .toList(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Term Section Card ──────────────────────────────────────────────────────
  Widget _termSection({
    required String number,
    required String title,
    required IconData icon,
    required Color color,
    required String body,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Theme(
        data: ThemeData(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          leading: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 22, color: color),
          ),
          title: Row(
            children: [
              Text(
                number,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: color,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1A1A2E),
                  ),
                ),
              ),
            ],
          ),
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF9FAFB),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                body,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: const Color(0xFF4B5563),
                  height: 1.7,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Footer Card ────────────────────────────────────────────────────────────
  Widget _footerCard(bool isAr) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          const Icon(Icons.support_agent_outlined,
              color: AppTheme.primary, size: 28),
          const SizedBox(height: 10),
          Text(
            isAr ? 'هل لديك استفسار؟' : 'Have a question?',
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1A1A2E),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isAr
                ? 'للاستفسار عن أي بند من هذه الشروط، يُرجى التواصل مع المسؤول المباشر أو قسم تقنية المعلومات.'
                : 'For any inquiries about these terms, please contact your direct supervisor or the IT department.',
            style: GoogleFonts.inter(
              fontSize: 13,
              color: const Color(0xFF6B7280),
              height: 1.6,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
