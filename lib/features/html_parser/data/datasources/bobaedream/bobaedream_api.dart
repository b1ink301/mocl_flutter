import 'package:dio/dio.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocl_shared/entities/last_id.dart';
import 'package:mocl_shared/entities/mocl_comment_item.dart';
import 'package:mocl_shared/entities/mocl_details.dart';
import 'package:mocl_shared/entities/mocl_list_item.dart';
import 'package:mocl_shared/entities/mocl_main_item.dart';
import 'package:mocl_shared/entities/mocl_site_type.dart';
import 'package:mocl_shared/entities/sort_type.dart';
import 'package:mocl_flutter/core/error/failures.dart';
import 'package:mocl_shared/util/mocl_logger.dart';
import 'package:mocl_flutter/features/network/data/datasources/base_api.dart';

import 'package:mocl_shared/parser/base/base_parser.dart';
import 'package:mocl_shared/parser/bobaedream/bobaedream_parser.dart';

/// 보배드림 읽기는 비로그인도 가능하지만, 로그인 시 회원 전용/연령 제한 글을
/// 보려면 쿠키가 필요하므로 [getWithCookies] 로 로그인 쿠키를 함께 보낸다.
class const BobaedreamApi(super.dio, super.userAgent) extends BaseApi {
  @override
  Future<Either<Failure, Details>> detail(
    ListItem item,
    BaseParser parser,
  ) async {
    try {
      final String url = parser.urlByDetail(item.url, item.board, item.id);
      final String host = Uri.parse(parser.baseUrl).host;
      final Map<String, String> headers = {
        'Host': host,
        'User-Agent': userAgent,
      };
      Response<dynamic> response = await getWithCookies(
        url,
        parser.baseUrl,
        headers: headers,
      );
      MoclLogger.d(() => '[detail] $url response = ${response.statusCode}');
      if (response.statusCode == 200 &&
          response.data is String &&
          BobaedreamParser.isEmptyDetail(response.data as String)) {
        response = await _movedDetail(url, headers) ?? response;
      }
      return response.statusCode == 200
          ? await parser.detail(response)
          : Left(
              GetDetailFailure(
                message: 'response.statusCode = ${response.statusCode}',
              ),
            );
    } on DioException catch (e) {
      return Left(failureFromDio(e));
    } catch (e) {
      return Left(GetDetailFailure(message: e.toString()));
    }
  }

  /// 원래 게시판으로 옮겨진 글은 모바일 상세가 빈 응답이다. PC 주소가 알려 주는 원글을
  /// 모바일로 다시 받는다. 원글을 못 찾으면 null(빈 응답 그대로 실패 처리).
  Future<Response<dynamic>?> _movedDetail(
    String url,
    Map<String, String> headers,
  ) async {
    final String? pcUrl = BobaedreamParser.pcViewUrl(url);
    if (pcUrl == null) return null;
    final Response<dynamic> pc = await get(
      pcUrl,
      headers: {'User-Agent': userAgent},
    );
    final Object? data = pc.data;
    final String? moved = data is String
        ? BobaedreamParser.movedDetailUrl(data)
        : null;
    MoclLogger.d(() => '[detail] moved $pcUrl -> $moved');
    if (moved == null || moved == url) return null;
    return getWithCookies(
      moved,
      'https://m.bobaedream.co.kr',
      headers: headers,
    );
  }

  @override
  Future<Either<Failure, List<ListItem>>> list(
    MainItem item,
    int page,
    LastId lastId,
    SortType sortType,
    BaseParser parser,
    Future<List<int>> Function(SiteType, List<int>) isReads,
  ) async {
    try {
      final String url = parser.urlByList(
        item.url,
        item.board,
        page,
        sortType,
        lastId,
      );
      final String host = Uri.parse(parser.baseUrl).host;
      final Map<String, String> headers = {
        'Host': host,
        'User-Agent': userAgent,
      };
      final Response<dynamic> response = await getWithCookies(
        url,
        parser.baseUrl,
        headers: headers,
      );
      MoclLogger.d(() => '[getList] $url response = ${response.statusCode}');
      return response.statusCode == 200
          ? await parser.list(response, lastId, item.text, isReads)
          : Left(
              GetListFailure(
                message: 'response.statusCode = ${response.statusCode}',
              ),
            );
    } on DioException catch (e) {
      return Left(failureFromDio(e));
    } catch (e) {
      return Left(GetListFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<MainItem>>> main(BaseParser parser) async {
    try {
      final String url = parser.urlByMain();
      final String host = Uri.parse(parser.baseUrl).host;
      final Map<String, String> headers = {
        'Host': host,
        'User-Agent': userAgent,
      };
      final Response<dynamic> response = await getWithCookies(
        url,
        parser.baseUrl,
        headers: headers,
      );
      MoclLogger.d(() => '[getMain] $url response = ${response.statusCode}');
      return response.statusCode == 200
          ? await parser.main(response)
          : Left(
              GetMainFailure(
                message: 'response.statusCode = ${response.statusCode}',
              ),
            );
    } on DioException catch (e) {
      return Left(failureFromDio(e));
    } catch (e) {
      return Left(GetMainFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<ListItem>>> searchList(
    MainItem item,
    int page,
    LastId lastId,
    SortType sortType,
    String keyword,
    BaseParser parser,
    Future<List<int>> Function(SiteType, List<int>) isReads,
  ) async {
    try {
      final String url = parser.searchListUrl(
        item.url,
        item.board,
        page,
        keyword,
        lastId,
      );
      final String host = Uri.parse(parser.baseUrl).host;
      final Map<String, String> headers = {
        'Host': host,
        'Referer': item.url,
        'User-Agent': userAgent,
      };
      final Response<dynamic> response = await getWithCookies(
        url,
        parser.baseUrl,
        headers: headers,
      );
      MoclLogger.d(() => '[searchList] $url response = ${response.statusCode}');
      return response.statusCode == 200
          ? await parser.list(response, lastId, item.text, isReads)
          : Left(
              GetListFailure(
                message: 'response.statusCode = ${response.statusCode}',
              ),
            );
    } on DioException catch (e) {
      return Left(failureFromDio(e));
    } catch (e) {
      return Left(GetListFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<CommentItem>>> comments(
    ListItem item,
    BaseParser parser,
    int page,
  ) => throw UnimplementedError();
}
