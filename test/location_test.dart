import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:baseera/location.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Loc.city = 'القاهرة';
    Loc.named = false;
    Loc.fixed = false;
  });

  test('no fix, no name: the Cairo fallback', () {
    expect(Loc.label, 'القاهرة');
  });

  test('a fix without a name says موقعك الحالي', () {
    Loc.fixed = true;
    expect(Loc.label, 'موقعك الحالي');
  });

  test('a name the user typed wins over everything', () async {
    Loc.fixed = true;
    await Loc.setName('طنطا');
    expect(Loc.label, 'طنطا');
    final sp = await SharedPreferences.getInstance();
    expect(sp.getString('loc-city'), 'طنطا');
  });

  test('clearing the name goes back to موقعك الحالي', () async {
    Loc.fixed = true;
    await Loc.setName('طنطا');
    await Loc.setName('  ');
    expect(Loc.label, 'موقعك الحالي');
    final sp = await SharedPreferences.getInstance();
    expect(sp.getString('loc-city'), isNull);
  });
}
