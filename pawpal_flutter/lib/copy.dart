// Labels shared by screens and editors, from the web app's views.
import 'logic/care.dart';
import 'logic/format.dart';

class EntryType {
  const EntryType(this.label, this.tone);
  final String label, tone;
}

const entryTypes = {
  'weight': EntryType('Weight', 'lilac'),
  'meal': EntryType('Feeding', 'peach'),
  'water': EntryType('Water', 'mint'),
  'exercise': EntryType('Exercise', 'mint'),
  'mood': EntryType('Mood', 'butter'),
  'appetite': EntryType('Appetite', 'peach'),
  'grooming': EntryType('Grooming', 'butter'),
  'note': EntryType('Care note', 'paper'),
  'vet': EntryType('Vet visit', 'lilac'),
  'vaccine': EntryType('Vaccination', 'lilac'),
  'medication': EntryType('Medication', 'lilac'),
};

const moods = {'great': 'Great', 'good': 'Good', 'okay': 'Okay', 'low': 'Low', 'unwell': 'Unwell'};
const appetites = {'more': 'Eating more than usual', 'normal': 'Normal', 'less': 'Eating less than usual', 'none': 'Not eating'};
const species = ['Dog', 'Cat', 'Rabbit', 'Bird', 'Other'];
const sexes = {'': 'Not set', 'female': 'Female', 'male': 'Male', 'unknown': 'Unknown'};
const currencies = {
  'USD': 'US dollar', 'EUR': 'Euro', 'GBP': 'British pound', 'PKR': 'Pakistani rupee', 'INR': 'Indian rupee',
  'AED': 'UAE dirham', 'CAD': 'Canadian dollar', 'AUD': 'Australian dollar', 'JPY': 'Japanese yen', 'SAR': 'Saudi riyal',
};

String entryTitle(Json entry) {
  String? s(String key) => str(entry[key]).isEmpty ? null : entry[key] as String;
  switch (entry['kind']) {
    case 'weight':
      return 'Weight: ${formatWeight(entry['weight'] as num)}';
    case 'exercise':
      return 'Exercise${entry['minutes'] != null ? ': ${entry['minutes']} min' : ''}';
    case 'mood':
      return 'Mood: ${moods[entry['level']] ?? 'Noted'}';
    case 'appetite':
      return 'Appetite: ${appetites[entry['level']] ?? 'Noted'}';
    case 'vet':
      return 'Vet visit${s('reason') != null ? ': ${s('reason')}' : ''}';
    case 'vaccine':
      return 'Vaccination${s('vaccine') != null ? ': ${s('vaccine')}' : ''}';
    case 'medication':
      return 'Medication${s('medication') != null ? ': ${s('medication')}' : ''}';
    default:
      return '${entryTypes[entry['kind']]!.label}${s('detail') != null ? ': ${s('detail')}' : ''}';
  }
}

/// Routine suggestions in onboarding. `forSpecies` lists the species a suggestion starts checked for.
class RoutineChoice {
  const RoutineChoice(this.key, this.title, this.category, this.time, this.repeat, this.forSpecies);
  final String key, title, category, time, repeat, forSpecies;
}

const routineChoices = [
  RoutineChoice('breakfast', 'Breakfast', 'meal', '07:30', 'daily', 'Dog Cat Rabbit Bird Other'),
  RoutineChoice('dinner', 'Dinner', 'meal', '18:00', 'daily', 'Dog Cat Rabbit Bird Other'),
  RoutineChoice('water', 'Fresh water', 'water', '08:00', 'daily', 'Cat Rabbit Bird Other'),
  RoutineChoice('walk', 'Morning walk', 'walk', '08:15', 'daily', 'Dog'),
  RoutineChoice('evening-walk', 'Evening walk', 'walk', '19:00', 'daily', 'Dog'),
  RoutineChoice('play', 'Playtime', 'play', '17:30', 'daily', 'Cat Rabbit Bird'),
  RoutineChoice('brush', 'Brushing', 'grooming', '19:30', 'weekly', ''),
  RoutineChoice('litter', 'Clean the litter box', 'other', '20:00', 'daily', 'Cat'),
  RoutineChoice('meds', 'Medication', 'medication', '20:00', 'daily', ''),
  RoutineChoice('weigh', 'Monthly weigh-in', 'health', '10:00', 'monthly', ''),
];

String pronoun(Json? pet) => pet?['sex'] == 'male' ? 'his' : pet?['sex'] == 'female' ? 'her' : 'their';

/// Care priorities in onboarding, and the routine items each one turns on.
const carePriorities = {
  'meals': ('Meals', ['breakfast', 'dinner', 'water']),
  'walks': ('Walks and play', ['walk', 'evening-walk', 'play']),
  'grooming': ('Grooming', ['brush', 'litter']),
  'meds': ('Medications', ['meds']),
  'vet': ('Vet visits and weight', ['weigh']),
};
