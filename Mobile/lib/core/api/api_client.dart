import '../system/system_state.dart' show SystemEvents;
import 'package:dio/dio.dart';
import '../utils/constants.dart';
import '../services/auth_service.dart';
import '../services/biometric_service.dart';
import '../services/socket_service.dart';
import 'api_endpoints.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';
import 'package:flutter/foundation.dart';

class ApiClient {
  ApiClient._();
  static Dio? _instance;

  static Dio get instance {
    _instance ??= _createDio();
    return _instance!;
  }

  static Future<({String? token, bool rejected})>? _renewing;

  /// Trades the stored refresh token for a new access token. The server makes
  /// every refresh token single-use (it hands back a new one each time), so
  /// the new one is saved straight away - also the biometric copy - and
  /// several requests failing at once share ONE renewal instead of each
  /// spending the same refresh token.
  static Future<({String? token, bool rejected})> _renewLogin(Dio dio) {
    return _renewing ??=
        _doRenewLogin(dio).whenComplete(() => _renewing = null);
  }

  static Future<({String? token, bool rejected})> _doRenewLogin(Dio dio) async {
    final refreshToken = await AuthService.getRefreshToken();
    if (refreshToken == null) return (token: null, rejected: true);
    try {
      final refreshDio = Dio(
        BaseOptions(baseUrl: AppConstants.apiBaseUrl),
      )..httpClientAdapter = dio.httpClientAdapter;
      final response = await refreshDio.post(
        AppEndpoints.refreshToken,
        data: {'refreshToken': refreshToken},
      );
      final token = response.data['token'] as String?;
      if (token == null) return (token: null, rejected: true);
      await AuthService.saveAccessToken(token);
      final rotated = response.data['refreshToken'];
      if (rotated is String && rotated.isNotEmpty) {
        await AuthService.saveRefreshToken(rotated);
        // keep the Face ID / fingerprint copy current, or it would be a
        // spent token the next time it is used
        if (await BiometricService.isEnabled) {
          await BiometricService.saveRefreshToken(rotated);
        }
      }
      return (token: token, rejected: false);
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      return (token: null, rejected: code == 401 || code == 403);
    } catch (_) {
      return (token: null, rejected: false);
    }
  }

  static Dio _createDio() {
    final dio = Dio(
      BaseOptions(
        baseUrl: AppConstants.apiBaseUrl,
        connectTimeout: AppConstants.connectTimeout,
        receiveTimeout: AppConstants.receiveTimeout,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    // JWT interceptor
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await AuthService.getAccessToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
        onError: (error, handler) async {
          // A hosting server that has been asleep takes 30-50 s to wake, so the first
          // read after a quiet spell can time out while it is still starting. Reads are
          // safe to repeat: try a timed-out GET once more before giving up. (Writes are
          // never repeated here: a payment or order must not be sent twice.)
          if (error.requestOptions.method == 'GET' &&
              error.requestOptions.extra['retriedAfterTimeout'] != true &&
              (error.type == DioExceptionType.connectionTimeout ||
                  error.type == DioExceptionType.receiveTimeout)) {
            try {
              error.requestOptions.extra['retriedAfterTimeout'] = true;
              return handler.resolve(await dio.fetch(error.requestOptions));
            } on DioException catch (e) {
              return handler.next(e);
            }
          }

          // Tell the app what the server (or the network) is saying, so it can
          // show the maintenance or offline screen instead of a bare error.
          final body = error.response?.data;
          if (error.response?.statusCode == 503 &&
              body is Map &&
              body['maintenanceMode'] == true) {
            SystemEvents.maintenance?.call();
          } else if (error.response == null &&
              (error.type == DioExceptionType.connectionError ||
                  error.type == DioExceptionType.connectionTimeout)) {
            SystemEvents.unreachable?.call();
          }

          // 401 → try refresh token → retry
          if (error.response?.statusCode == 401) {
            // A request that carried a token: if it cannot be renewed the
            // person was signed out and has to log in again.
            final hadToken =
                error.requestOptions.headers['Authorization'] != null;
            final sentToken =
                (error.requestOptions.headers['Authorization'] as String?)
                    ?.replaceFirst('Bearer ', '');
            // Another request may already have renewed the login while this
            // one was in flight: then just retry with the token now stored.
            final storedToken = await AuthService.getAccessToken();
            String? newToken;
            var rejected = false;
            if (storedToken != null &&
                storedToken.isNotEmpty &&
                sentToken != null &&
                sentToken != storedToken) {
              newToken = storedToken;
            } else {
              final outcome = await _renewLogin(dio);
              newToken = outcome.token;
              rejected = outcome.rejected;
            }
            if (newToken != null) {
              // M27: the socket authenticates once, at connect time
              // (see Backend/socket.js's io.use() middleware) - without
              // this, it keeps running under the token that was just
              // refreshed (i.e. one we already know is stale/expiring),
              // until it happens to drop and reconnect for some
              // unrelated reason. reconnectWithToken (not a plain
              // disconnect+connect) preserves room memberships across
              // the reconnect - see socket_service.dart.
              if (SocketService().isConnected) {
                SocketService().reconnectWithToken(newToken);
              }
              // Retry the original request with the new token. If THAT fails
              // (a real error from the server), the person is still signed in.
              error.requestOptions.headers['Authorization'] =
                  'Bearer $newToken';
              try {
                final retryResponse = await dio.fetch(error.requestOptions);
                return handler.resolve(retryResponse);
              } on DioException catch (e) {
                return handler.next(e);
              }
            }
            if (rejected && hadToken) {
              await AuthService.clearAll();
              SystemEvents.sessionExpired?.call();
            }
          }
          return handler.next(error);
        },
      ),
    );

    if (kDebugMode) {
      dio.interceptors.add(PrettyDioLogger(
        requestHeader: true,
        requestBody: true,
        responseBody: true,
        responseHeader: false,
        error: true,
        compact: true,
        maxWidth: 90,
      ));
    }

    return dio;
  }
}

// Convenience typed wrapper for API calls
class ApiResponse<T> {
  final T? data;
  final String? error;
  final bool success;

  const ApiResponse.success(this.data)
      : error = null,
        success = true;
  const ApiResponse.failure(this.error)
      : data = null,
        success = false;
}
