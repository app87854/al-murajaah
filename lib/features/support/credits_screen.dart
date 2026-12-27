import 'package:flutter/material.dart';

import '../../core/theme/product_components.dart';

class CreditsScreen extends StatelessWidget {
  const CreditsScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('الشكر والتقدير')),
    body: ListView(
      padding: AppSpace.page,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  image: true,
                  label: 'Goni Muhammad Bukar Zarami',
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.asset(
                      'assets/credits/zarami.png',
                      width: 104,
                      height: 140,
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      excludeFromSemantics: true,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(zaramiCredit),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpace.section),
        const Text(
          'أسماء السور ونقلها الصوتي: Tanzil Quran Metadata v1.0، © 2008–2009 Tanzil.info، مُعلنة برخصة CC-BY (الإصدار غير محدد). وقد عُدّلت الأسماء والأسماء البديلة لهذا التطبيق.\n\nالخط العربي: Noto Sans Arabic، مرخّص بموجب SIL Open Font License. وتتوفر تراخيص الخطوط والبرمجيات الكاملة في الإعدادات.',
        ),
      ],
    ),
  );
}

const zaramiCredit = r'''Goni Muhammad Bukar Zarami

أحد أئمة An-Nur Masjid في Abuja، والقارئ الرئيسي في Al-Murāja'ah برواية Imam Hafs عن Imam Aasim ibn Abi al-Najud رحمهم الله

التوزيع والتسجيل بالإجازة
كما في Digital Qur'anic Archives

حفظه الله ﷻ وجزاه خيرًا وفيرًا.''';
