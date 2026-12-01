/// `tel:` target for a South African phone number as people type it:
/// digits only, with the trunk 0 folded into +27 (`+27 071 …` and `071 …`
/// both → `tel:+2771…`). Null when [phone] has no digits.
String? telUri(String? phone) {
  var digits = (phone ?? '').replaceAll(RegExp(r'[^\d+]'), '');
  if (!digits.contains(RegExp(r'\d'))) return null;
  if (digits.startsWith('+270')) digits = '+27${digits.substring(4)}';
  if (digits.startsWith('0')) digits = '+27${digits.substring(1)}';
  return 'tel:$digits';
}
