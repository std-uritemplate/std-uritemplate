import 'package:std_uritemplate/std_uritemplate.dart';
import 'package:test/test.dart';

void main() {
  test('RFC 6570 section 1.2 example', () {
    expect(
      StdUriTemplate.expand('{?x,y}', {'x': '1024', 'y': '768'}),
      '?x=1024&y=768',
    );
  });
}
