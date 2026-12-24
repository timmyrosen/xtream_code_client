import 'package:xml/xml.dart';
import 'package:xtream_code_client/src/model/epg/epg.dart';

/// Parses EPG (Electronic Program Guide) data from XML format.
class EpgParser {
  /// Parses the given XML string and returns a [EPG] object.
  ///
  /// This method uses DOM parsing which loads the entire XML into memory.
  EPG parse(String xmlString, {bool includeChannels = false}) {
    final document = XmlDocument.parse(xmlString);
    return EPG.fromXmlElement(
      document.rootElement,
      includeChannels: includeChannels,
    );
  }
}
