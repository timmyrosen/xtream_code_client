import 'package:xml/xml_events.dart';

/// Validate the entire XMLTV document even when consumers process it in batches.
Stream<List<XmlEvent>> xmltvEvents(Stream<String> input) =>
    _alignEntities(input).toXmlEvents(
      validateDocument: true,
      validateNesting: true,
    );

// xml 6 decodes text entities per chunk. Keep a trailing incomplete
// reference together so a split "&amp;" is decoded exactly once.
Stream<String> _alignEntities(Stream<String> input) async* {
  var pending = '';
  await for (final chunk in input) {
    final text = pending.isEmpty ? chunk : pending + chunk;
    final amp = text.lastIndexOf('&');
    if (amp >= 0 && !text.contains(';', amp) && !text.contains('<', amp)) {
      pending = text.substring(amp);
      if (amp > 0) yield text.substring(0, amp);
    } else {
      pending = '';
      yield text;
    }
  }
  if (pending.isNotEmpty) yield pending;
}
