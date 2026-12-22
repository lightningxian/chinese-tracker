import 'package:flutter/material.dart';

import 'exercise_screen.dart';

/// Practise wrong questions again: those of one own result ([resultId]), or
/// the ones due on the student's mistakes list. The exercise player does the
/// work; the round saves no result, only the list changes.
class MistakesScreen extends StatelessWidget {
  const MistakesScreen({super.key, this.resultId});

  final String? resultId;

  @override
  Widget build(BuildContext context) => ExerciseScreen.mistakes(resultId: resultId);
}
