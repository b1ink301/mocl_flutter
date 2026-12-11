import 'package:mocl_shared/parser/bobaedream/bobaedream_parser.dart';
import 'package:test/test.dart';

void main() {
  group('보배드림 옮겨진 글', () {
    test('BOM 만 온 모바일 상세는 빈 응답이다', () {
      expect(BobaedreamParser.isEmptyDetail('﻿'), isTrue);
      expect(BobaedreamParser.isEmptyDetail('﻿\n '), isTrue);
      expect(
        BobaedreamParser.isEmptyDetail(
          "﻿<script>alert('삭제된 글 입니다.');history.back();</script>",
        ),
        isFalse,
      );
    });

    test('모바일 상세 주소를 PC 주소로 바꾼다', () {
      expect(
        BobaedreamParser.pcViewUrl(
          'https://m.bobaedream.co.kr/board/bbs_view/best/1049094/2/6',
        ),
        'https://www.bobaedream.co.kr/view?code=best&No=1049094',
      );
      expect(BobaedreamParser.pcViewUrl('https://m.bobaedream.co.kr/'), isNull);
    });

    test('PC 응답의 이동 스크립트에서 원글 모바일 주소를 찾는다', () {
      expect(
        BobaedreamParser.movedDetailUrl(
          "<script>location.href='/view?code=strange&No=7022845';</script>",
        ),
        'https://m.bobaedream.co.kr/board/bbs_view/strange/7022845',
      );
      expect(BobaedreamParser.movedDetailUrl('<html></html>'), isNull);
    });
  });
}
