import 'package:flutter_test/flutter_test.dart';
import 'package:mindarena/data/bec_centres.dart';

void main() {
  test('centre codes are unique and well formed', () {
    final codes = becCentres.map((c) => c.code).toList();
    expect(codes.toSet(), hasLength(codes.length));
    expect(codes.every(RegExp(r'^BW\d{3}$').hasMatch), isTrue);
    expect(becCentres.map((c) => c.type).toSet(), {'Government', 'Private'});
  });

  test('search matches name, town, region and code', () {
    expect(searchCentres('swaneng').single.code, 'BW801');
    expect(searchCentres('bw814').single.name, 'Maun Senior Secondary School');
    expect(searchCentres('kgatleng').single.code, 'BW807');
    expect(searchCentres('').length, becCentres.length);
  });

  test('saved profiles map back to their centre', () {
    expect(centreForSchool('Swaneng Hill School', 'Central')?.code, 'BW801');
    expect(centreForSchool(' swaneng hill school ')?.code, 'BW801');
    expect(centreForSchool('Swaneng Hill School', 'Kweneng'), isNull);
    expect(centreForSchool('Hilltop High'), isNull);
  });
}
