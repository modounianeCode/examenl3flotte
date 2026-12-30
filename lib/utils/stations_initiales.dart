import '../models/station.dart';

/// Les 5 stations fictives chargées au premier lancement.
/// Identifiants fixes (1 à 5) pour éviter les doublons lors de la synchro.
const List<Station> stationsInitiales = [
  Station(
    id: 1,
    nom: 'Station Oasis Thiès',
    ville: 'Thiès',
    adresse: 'Route de Dakar',
    contact: '+221 33 951 10 01',
  ),
  Station(
    id: 2,
    nom: 'Station Horizon Mbour',
    ville: 'Mbour',
    adresse: 'Avenue Caroline Faye',
    contact: '+221 33 957 20 02',
  ),
  Station(
    id: 3,
    nom: 'Station Teranga Rufisque',
    ville: 'Rufisque',
    adresse: 'Route de Bargny',
    contact: '+221 33 836 30 03',
  ),
  Station(
    id: 4,
    nom: 'Station Sahel Diamniadio',
    ville: 'Diamniadio',
    adresse: 'Sortie Pôle urbain',
    contact: '+221 33 858 40 04',
  ),
  Station(
    id: 5,
    nom: 'Station Baobab Kaolack',
    ville: 'Kaolack',
    adresse: 'Route de Kaolack Centre',
    contact: '+221 33 941 50 05',
  ),
];
