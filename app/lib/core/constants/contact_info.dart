/// Human contact channels — shown across the pre-signup flow and the
/// client portal so anyone can reach a person fast (doc: new-business
/// trust signal, not in the original spec docs).
abstract final class ContactInfo {
  ContactInfo._();

  /// Display text, as on the website (`web/lib/constants.ts`): "+27 071…"
  /// mixes the country code with the trunk 0 and isn't dialable as shown.
  static const phoneDisplay = '071 909 0839';

  /// `tel:` target — digits only, leading 0 dropped after the country code.
  static const phoneUri = 'tel:+27719090839';

  static const email = 'info@strongbox.co.za';
  static const emailUri = 'mailto:info@strongbox.co.za';

  /// The marketing site — pricing, calculators and sign-up CTAs live there.
  static const websiteUrl = 'https://strongbox.co.za';
  static const pricingUrl = '$websiteUrl/pricing';
  static const aboutUrl = '$websiteUrl/about';
}
