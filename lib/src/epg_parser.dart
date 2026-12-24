import 'package:xml/xml.dart';
import 'package:xml/xml_events.dart';
import 'package:xtream_code_client/src/model/epg/epg.dart';
import 'package:xtream_code_client/src/xmltv_events.dart';

/// Parses EPG (Electronic Program Guide) data from XML format.
class EpgParser {
  /// Materialize only one XMLTV child at a time.
  EPG parse(String xmlString, {bool includeChannels = false}) {
    final reader = _GuideReader(includeChannels);
    for (final event in parseEvents(
      xmlString,
      validateDocument: true,
      validateNesting: true,
    )) {
      reader.add(event);
    }
    return reader.guide;
  }

  /// Read a guide incrementally. Await each batch before requesting the next
  /// to avoid retaining the complete XML or all programme objects in memory.
  Stream<EPG> parseBatches(Stream<String> input) async* {
    final reader = _GuideReader(true);
    await for (final events in xmltvEvents(input)) {
      for (final event in events) {
        reader.add(event);
        if (reader.count >= 500) yield reader.takeBatch();
      }
    }
    if (reader.count > 0) yield reader.takeBatch();
  }
}

class _GuideReader {
  _GuideReader(this.includeChannels);

  final bool includeChannels;
  final List<XmlEvent> _child = [];
  int _depth = 0;
  EPG guide = EPG(channels: [], programmes: []);

  int get count => guide.channels.length + guide.programmes.length;

  EPG takeBatch() {
    final batch = guide;
    guide = EPG(channels: [], programmes: []);
    return batch;
  }

  void add(XmlEvent event) {
    const decoder = XmlNodeDecoder();
    if (event is XmlStartElementEvent) {
      if (_depth == 0) {
        final root = XmlStartElementEvent(event.name, event.attributes, true);
        guide =
            EPG.fromXmlElement(decoder.convert([root]).single as XmlElement);
      } else if (_depth == 1 &&
          (event.name == 'programme' ||
              (includeChannels && event.name == 'channel'))) {
        _child.add(event);
      } else if (_child.isNotEmpty) {
        _child.add(event);
      }
      if (!event.isSelfClosing) _depth++;
    } else {
      if (event is XmlEndElementEvent) _depth--;
      if (_child.isNotEmpty) _child.add(event);
    }
    if (_depth == 1 && _child.isNotEmpty) {
      final element = decoder.convert(_child).single as XmlElement;
      _child.clear();
      if (element.name.qualified == 'channel') {
        guide.channels.add(Channel.fromXmlElement(element));
      } else {
        guide.programmes.add(Programme.fromXmlElement(element));
      }
    }
  }
}
