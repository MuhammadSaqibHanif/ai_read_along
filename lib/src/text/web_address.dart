// The signs * _ ~ at the end are Markdown: "**https://dart.dev/guides**".
final _webAddress = RegExp(
  r'<?https?://(?:www\.)?([A-Za-z0-9.-]*[A-Za-z0-9])(?::\d+)?'
  r'(?:[/?#](?:[!#-;=?-~]*[#-&+/-9=@-Za-z-])?)?>?',
);

/// Makes web addresses short: "https://dart.dev/guides" is "dart.dev".
///
/// Nobody wants to hear a long web address. The name of the site is enough.
String shortenWebAddresses(String text) =>
    text.replaceAllMapped(_webAddress, (m) => m[1]!);
