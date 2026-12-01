import 'package:flutter_test/flutter_test.dart';
import 'package:meditech/utils/validators.dart';

void main() {
  // Mobile numbers
  test('mobile number rules', () {
    expect(Validators.mobile('09171234567'), isNull);
    expect(Validators.mobile('9171234567'), isNotNull);
    expect(Validators.mobile(''), 'Required.');
  });

  test('pharmacy contact number is valid and at most 11 digits', () {
    expect(Validators.contactNumber('0333201234'), isNull);
    expect(Validators.contactNumber('09171234567'), isNull);
    expect(Validators.contactNumber('091712345678'), isNotNull);
    expect(Validators.contactNumber('0917-123-4567'), isNotNull);
  });

  test(
    'branch address must contain a locality and be within length limits',
    () {
      expect(Validators.address('12 Rizal St, Iloilo City'), isNull);
      expect(Validators.address(''), 'Required.');
      expect(Validators.address('123'), 'Include a street or locality name.');
      expect(Validators.address(List.filled(201, 'a').join()), isNotNull);
    },
  );

  // Names allow ñ, hyphens, and apostrophes
  test('name rules', () {
    expect(Validators.name('Dela Cruz'), isNull);
    expect(Validators.name("Peña-O'Neil"), isNull);
    expect(Validators.name('J'), isNotNull);
    expect(Validators.name('', optional: true), isNull);
  });

  test('FDA LTO digit rules', () {
    expect(Validators.ltoDigits('1234567890123'), isNull);
    expect(Validators.ltoDigits('123456789012'), isNotNull);
    expect(Validators.ltoDigits(''), 'Required.');
    expect(Validators.ltoFullNumber('1234567890123'), 'LTO-1234567890123');
    expect(
      Validators.ltoDigitsFromStored('LTO-1234567890123'),
      '1234567890123',
    );
  });

  // Passwords need a letter and a number
  test('password rules', () {
    expect(Validators.password('Test1234'), isNull);
    expect(Validators.password('testtest'), isNotNull);
    expect(Validators.confirmPassword('Test1234', 'Test1234'), isNull);
    expect(
      Validators.confirmPassword('Test123', 'Test1234'),
      'Passwords do not match.',
    );
  });
}
