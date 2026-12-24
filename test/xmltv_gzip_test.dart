import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:test/test.dart';
import 'package:xml/xml.dart';
import 'package:xtream_code_client/xtream_code_client.dart';

const _xml = '''
<?xml version="1.0"?>
<tv source-info-name="Example">
  <channel id="1"><display-name>Åland 東京</display-name></channel>
  <channel id="2"/>
  <other><programme channel="ignored"/></other>
  <programme channel="1"><title>News &amp; Sport</title></programme>
  <programme channel="2"><title><![CDATA[ABC]]></title></programme>
</tv>''';

Future<EPG> _fetch(List<int> bytes, {bool channels = true}) => runWithClient(
      () => getEpgByUrl(
        url: 'https://example.com/guide',
        includeChannels: channels,
        parserOptions: const ParserOptions(
          backgroundParsingMode: BackgroundParsingMode.always,
        ),
      ),
      () => MockClient((_) async => Response.bytes(bytes, 200)),
    );

void main() {
  final bytes = utf8.encode(_xml);
  final compressed = gzip.encode(bytes);

  test('gzip without headers or suffix, fetch => full UTF-8 guide', () async {
    final guide = await _fetch(compressed);
    expect(guide.sourceInfoName, 'Example');
    expect(guide.channels.first.displayNames.single.value, 'Åland 東京');
    expect(guide.channels.last.id, '2');
    expect(guide.programmes.map((p) => p.channel), ['1', '2']);
    expect(guide.programmes.first.titles.single.value, 'News & Sport');
    expect(guide.programmes.last.titles.single.value, 'ABC');
  });

  test('plain XML, disable channels => programmes only', () async {
    final guide = await _fetch(bytes, channels: false);
    expect(guide.channels, isEmpty);
    expect(guide.programmes, hasLength(2));
  });

  test('gzip, v2 full and lite => both decode', () async {
    final client = XtreamClient(
      url: 'https://example.com',
      username: 'user',
      password: 'pass',
      httpClient: MockClient((_) async => Response.bytes(compressed, 200)),
    );
    addTearDown(client.close);
    expect((await client.epgData()).programmes, hasLength(2));
    expect((await client.epgLiteData()).channels.first.displayNames.single,
        'Åland 東京');
  });

  test('corrupt gzip, fetch => fails without returning an empty guide',
      () async {
    await expectLater(_fetch([0x1f, 0x8b, 0]), throwsA(anything));
  });

  test('tiny XML chunks, split tags and entities => preserve content',
      () async {
    final input = Stream<String>.fromIterable(_xml.split(''));
    final guide = await EpgParser().parseBatches(input).single;
    expect(guide.channels.first.displayNames.single.value, 'Åland 東京');
    expect(guide.programmes.first.titles.single.value, 'News & Sport');
    expect(guide.programmes.last.titles.single.value, 'ABC');
  });

  test('exact batch boundary, parse => no empty trailing batch', () async {
    final xml = '<tv>${'<programme channel="1"/>' * 1000}</tv>';
    final sizes = await EpgParser()
        .parseBatches(Stream.value(xml))
        .map((batch) => batch.programmes.length)
        .toList();
    expect(sizes, [500, 500]);
  });

  test('truncated XML, parse => reject partial guide', () {
    expect(
      () => EpgParser().parse('<tv><programme channel="1"/>'),
      throwsA(isA<XmlTagException>()),
    );
  });
}
