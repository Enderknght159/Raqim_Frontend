import 'package:flutter/material.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_reveal.dart';
import '../../../../core/widgets/section_header.dart';

/// E15 — Tools: contextual export · barcode PDF · tasmi' sheets.
///
/// Kept as a pushed detail route (`/admin/tools`). The prototype has no
/// dedicated screen for this legacy hub, so it wears the same deep cover
/// frame as the system pages (back button, rounded sheet, revealed cards)
/// while keeping its three sections and texts intact.
class AdminToolsScreen extends StatelessWidget {
  const AdminToolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return RaqimCoverScaffold(
      coverHeight: 220,
      backdrop: RaqimBackdropVariant.deep,
      title: 'الأدوات',
      subtitle: 'تصدير سياقي · باركود PDF · أوراق التسميع',
      showBack: true,
      cover: const _ToolsCover(),
      slivers: [
        SliverToBoxAdapter(
          child: RaqimReveal(
            index: 0,
            child: _ToolsCard(
              iconName: RaqimIcons.download,
              title: 'التصدير',
              body:
                  'التصدير السياقي: يظهر زر «تصدير» داخل كل قائمة/تقرير لتنزيل النتائج المفلترة بصيغة Excel. ولتصدير كيان محدد أو نسخة شاملة واستيراد الملفات استخدم «الاستيراد والتصدير» من شاشة النظام.',
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 12)),
        SliverToBoxAdapter(
          child: RaqimReveal(
            index: 1,
            child: _ToolsCard(
              iconName: RaqimIcons.qr,
              title: 'باركود PDF',
              body:
                  'رموز QR جاهزة للطباعة على A4 (بطاقات أو ملصقات). متاحة من صفحة الدورة والحلقة والجلسة: اختر الطلاب ثم شارك الملف أو اطبعه.',
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 12)),
        SliverToBoxAdapter(
          child: RaqimReveal(
            index: 2,
            child: _ToolsCard(
              iconName: RaqimIcons.printer,
              title: 'أوراق التسميع',
              body: 'اختيار نوع الحلقة → أوراق A5 مُعبّأة بآخر وصول (يتطلب الخادم).',
            ),
          ),
        ),
      ],
    );
  }
}

class _ToolsCover extends StatelessWidget {
  const _ToolsCover();

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Padding(
      padding: EdgeInsets.fromLTRB(18, topInset + kRaqimCoverTopGap, 18, 30),
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            RaqimCoverBadge(iconName: RaqimIcons.layers, label: 'أدوات مساعدة'),
            SizedBox(height: 8),
            RaqimCoverTitle(text: 'الأدوات', large: true, maxLines: 1),
            RaqimCoverSub(
              text: 'تصدير سياقي · باركود PDF · أوراق التسميع.',
              maxLines: 2,
            ),
          ],
        ),
      ),
    );
  }
}

/// One tool section: paper card (squircle 33.6, 1.5 hairline) with the app's
/// [SectionHeader] and the explanatory body.
class _ToolsCard extends StatelessWidget {
  const _ToolsCard({
    required this.iconName,
    required this.title,
    required this.body,
  });

  final String iconName;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      radius: 33.6,
      borderColor: AppColors.borderStructural,
      borderWidth: 1.5,
      padding: const EdgeInsets.fromLTRB(13, 13, 13, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(iconName: iconName, title: title),
          const SizedBox(height: 6),
          Text(
            body,
            style: RaqimType.styleOf(
              RaqimType.bodySm,
              color: AppColors.textSecondary,
            ).copyWith(fontWeight: FontWeight.w500, height: 1.65),
          ),
        ],
      ),
    );
  }
}
