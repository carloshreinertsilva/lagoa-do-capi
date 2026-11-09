import 'admob_stub.dart' if (dart.library.io) 'admob_service.dart' as impl;
import 'ad_service.dart';

/// O AdMob no Android e no iOS; null na web e nos testes.
AdService? criaAdMob() => impl.criaAdMob();
