import 'package:flutter/foundation.dart';

@immutable
class MedicineItem {
  const MedicineItem({
    required this.id,
    required this.nameBn,
    required this.nameEn,
    required this.categoryBn,
    required this.categoryEn,
    required this.packBn,
    required this.packEn,
    required this.noteBn,
    required this.noteEn,
  });

  final String id;
  final String nameBn;
  final String nameEn;
  final String categoryBn;
  final String categoryEn;
  final String packBn;
  final String packEn;
  final String noteBn;
  final String noteEn;

  String name(bool bengali) => bengali ? nameBn : nameEn;

  String category(bool bengali) => bengali ? categoryBn : categoryEn;

  String pack(bool bengali) => bengali ? packBn : packEn;

  String note(bool bengali) => bengali ? noteBn : noteEn;
}

/// Demo catalogue for the local order flow.
///
/// No prices or stock levels are shown because no pharmacy partner is
/// connected, and prescription-only medicine is intentionally excluded.
const demoMedicineCatalog = [
  MedicineItem(
    id: 'paracetamol_500',
    nameBn: 'প্যারাসিটামল ৫০০ মি.গ্রা.',
    nameEn: 'Paracetamol 500 mg',
    categoryBn: 'জ্বর ও ব্যথা',
    categoryEn: 'Fever and pain',
    packBn: '১০ ট্যাবলেট',
    packEn: '10 tablets',
    noteBn: 'জ্বর বা হালকা ব্যথার জন্য সাধারণ ওষুধ। ডোজ চিকিৎসকের পরামর্শ অনুযায়ী নিন।',
    noteEn: 'A common medicine for fever or mild pain. Follow your doctor\'s dosing advice.',
  ),
  MedicineItem(
    id: 'ors_sachet',
    nameBn: 'ওরস্যালাইন স্যাশে',
    nameEn: 'Oral rehydration salts',
    categoryBn: 'পানিশূন্যতা',
    categoryEn: 'Dehydration',
    packBn: '৫টি স্যাশে',
    packEn: '5 sachets',
    noteBn: 'পানিশূন্যতায় স্যালাইন। তৈরি ও পান করার নিয়ম প্যাকেটে দেখুন।',
    noteEn:
        'For dehydration. Follow the preparation instructions on the packet.',
  ),
  MedicineItem(
    id: 'antacid_syrup',
    nameBn: 'অ্যান্টাসিড সিরাপ',
    nameEn: 'Antacid syrup',
    categoryBn: 'পেটের সমস্যা',
    categoryEn: 'Stomach',
    packBn: '১০০ মি.লি.',
    packEn: '100 ml',
    noteBn: 'অ্যাসিডিটির জন্য সাধারণ অ্যান্টাসিড। দীর্ঘদিনের সমস্যায় চিকিৎসকের পরামর্শ নিন।',
    noteEn:
        'A common antacid for acidity. See a doctor if the problem persists.',
  ),
  MedicineItem(
    id: 'vitamin_c',
    nameBn: 'ভিটামিন সি ট্যাবলেট',
    nameEn: 'Vitamin C tablets',
    categoryBn: 'সাপ্লিমেন্ট',
    categoryEn: 'Supplement',
    packBn: '২০ ট্যাবলেট',
    packEn: '20 tablets',
    noteBn: 'সাধারণ ভিটামিন সাপ্লিমেন্ট। এটি কোনো রোগের চিকিৎসা নয়।',
    noteEn: 'A general vitamin supplement. It does not treat any condition.',
  ),
  MedicineItem(
    id: 'first_aid_bandage',
    nameBn: 'ফার্স্ট এইড ব্যান্ডেজ',
    nameEn: 'First-aid bandage',
    categoryBn: 'প্রাথমিক সহায়তা',
    categoryEn: 'First aid',
    packBn: '১টি রোল',
    packEn: '1 roll',
    noteBn: 'ছোট কাটা বা স্ক্র্যাচ ঢেকে রাখার জন্য। গভীর ক্ষতে হাসপাতালে যান।',
    noteEn: 'For covering small cuts and scratches. Go to a hospital for deep wounds.',
  ),
  MedicineItem(
    id: 'hand_sanitizer',
    nameBn: 'হ্যান্ড স্যানিটাইজার',
    nameEn: 'Hand sanitizer',
    categoryBn: 'স্বাস্থ্যবিধি',
    categoryEn: 'Hygiene',
    packBn: '১০০ মি.লি.',
    packEn: '100 ml',
    noteBn: 'হাত পরিষ্কার রাখার জন্য। দাহ্য, আগুন থেকে দূরে রাখুন।',
    noteEn: 'For keeping hands clean. Flammable, keep away from fire.',
  ),
];

MedicineItem? medicineById(String id) {
  for (final item in demoMedicineCatalog) {
    if (item.id == id) return item;
  }
  return null;
}
