import 'dart:convert';

import 'package:archive/archive.dart';

/// XMLTV files may be gzip archives even without HTTP Content-Encoding.
/// Inspect the bytes because HTTP clients can also decompress transparently.
String decodeXmltv(List<int> bytes, {Encoding encoding = utf8}) {
  final bool compressed =
      bytes.length >= 2 && bytes[0] == 0x1f && bytes[1] == 0x8b;
  if (!compressed) return encoding.decode(bytes);

  // Bound expansion of untrusted archives before building the XML tree.
  final List<int> xml = const GZipDecoder().decodeBytes(
    bytes,
    maxOutputSize: 512 * 1024 * 1024,
    verify: true,
  );
  return encoding.decode(xml);
}
