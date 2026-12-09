import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:baseera/location.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Loc.city = 'القاهرة';
    Loc.named = false;
    Loc.fixed = false;
    Loc.manual = false;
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
  test('the nearest town is the one the fix is inside, and nothing far away claims it', () {
    // Tanta, the middle of the town.
    final tanta = Loc.nearestTown(30.7865, 31.0004);
    expect(tanta, isNotNull);
    expect(tanta!.town.name, 'طنطا');
    expect(tanta.km, lessThan(1));
    // Qutur, about 30 km north.
    final qutur = Loc.nearestTown(30.9689, 30.9574);
    expect(qutur!.town.name, 'قطور');
    // Somewhere in the Mediterranean: no town is close enough to be called his.
    expect(Loc.nearestTown(34.0, 30.0), isNull);
  });

  test('a name the user picked is not overwritten by the fix', () async {
    await Loc.setMarkaz('قطور', 30.9689, 30.9574);
    expect(Loc.manual, isTrue);
    expect(Loc.label, 'قطور');
    final near = Loc.nearestTown(30.7865, 31.0004);
    expect(near!.town.name, 'طنطا');
    // Even standing in Tanta, the name stays the one he chose.
    expect(Loc.label, 'قطور');
  });
}
