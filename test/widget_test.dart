import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fintrack/app/app.dart';

void main() {
  testWidgets('FinTrack app builds', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: FinTrackApp()));
    await tester.pump();
    expect(find.textContaining('FinTrack'), findsWidgets);
    // Allow splash timer to complete.
    await tester.pump(const Duration(milliseconds: 800));
  });
}
