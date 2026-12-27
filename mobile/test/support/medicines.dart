import 'package:monerbondhu_wellness/data/remote_content.dart';

/// Builds a medicine exactly like the parser would from a Firestore document.
RemoteMedicine testMedicine(
  String id, {
  String? name,
  int priceCents = 5000,
  bool prescriptionRequired = false,
  MedicineCategory category = MedicineCategory.painRelief,
  String? imageUrl,
  String packSize = '',
}) {
  final label = name ?? id;
  return RemoteMedicine(
    id: id,
    nameBn: label,
    nameEn: label,
    genericName: '',
    category: category,
    priceCents: priceCents,
    currency: 'BDT',
    prescriptionRequired: prescriptionRequired,
    packSize: packSize,
    descriptionBn: '',
    descriptionEn: '',
    imageUrl: imageUrl,
  );
}

/// Small catalogue used by the pharmacy tests.
List<RemoteMedicine> testMedicines() => [
  testMedicine('paracetamol_500', name: 'Napa 500', priceCents: 2500),
  testMedicine(
    'ors_sachet',
    name: 'ORS Sachet',
    priceCents: 600,
    category: MedicineCategory.firstAid,
  ),
];
