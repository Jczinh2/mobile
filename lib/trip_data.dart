import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

typedef Data = Map<String, dynamic>;
typedef Ride = QueryDocumentSnapshot<Data>;

bool isActive(String status) =>
    status == 'requested' || status == 'accepted' || status == 'underway';

String statusLabel(String status) => switch (status) {
      'requested' => 'Aguardando motorista',
      'accepted' => 'Motorista a caminho',
      'underway' => 'Em andamento',
      'completed' => 'Concluída',
      'cancelled' => 'Cancelada',
      _ => status,
    };

String money(num value) =>
    'R\$ ${value.toStringAsFixed(2).replaceAll('.', ',')}';

class Rates {
  const Rates({this.moto = 1.5, this.car = 2.0, this.commission = 15});

  factory Rates.from(Data? data) => Rates(
        moto: (data?['moto'] as num?)?.toDouble() ?? 1.5,
        car: (data?['car'] as num?)?.toDouble() ?? 2.0,
        commission: (data?['commission'] as num?)?.toInt() ?? 15,
      );

  final double moto;
  final double car;
  final int commission;

  double estimate(String vehicle, double km, double minutes) =>
      vehicle == 'Moto'
          ? (3 + km * moto + minutes * .15).clamp(5, double.infinity).toDouble()
          : (5 + km * car + minutes * .25).clamp(8, double.infinity).toDouble();
}

class TripData {
  final FirebaseFirestore db = FirebaseFirestore.instance;
  CollectionReference<Data> get rides => db.collection('rides');
  DocumentReference<Data> get rates => db.doc('settings/rates');
  DocumentReference<Data> profile(String uid) => db.doc('profiles/$uid');
  DocumentReference<Data> details(String id) =>
      rides.doc(id).collection('private').doc('details');

  DocumentReference<Data> active(String uid) => db.doc('activeRides/$uid');

  Query<Data> own(String uid, String role) => rides
      .where(role == 'driver' ? 'driverId' : 'passengerId', isEqualTo: uid);
  Query<Data> offers(String vehicle) => rides
      .where('status', isEqualTo: 'requested')
      .where('vehicle', isEqualTo: vehicle);

  Future<void> request({
    required User user,
    required String origin,
    required String destination,
    required String vehicle,
    required String payment,
    required double km,
    required double minutes,
    required GeoPoint location,
  }) async {
    final ride = rides.doc();
    await db.runTransaction((transaction) async {
      final currentRates = Rates.from((await transaction.get(rates)).data());
      if ((await transaction.get(active(user.uid))).exists) {
        throw StateError('Você já tem uma corrida ativa.');
      }
      transaction.set(active(user.uid), {'rideId': ride.id});
      transaction.set(ride, {
        'passengerId': user.uid,
        'driverId': null,
        'status': 'requested',
        'vehicle': vehicle,
        'payment': payment,
        'km': km,
        'minutes': minutes,
        'price': currentRates.estimate(vehicle, km, minutes),
        'commission': currentRates.commission,
        'createdAt': FieldValue.serverTimestamp(),
      });
      transaction.set(details(ride.id), {
        'origin': origin,
        'destination': destination,
        'pickup': location,
      });
    });
  }

  Future<void> advance(
      String id, String expected, String next, String uid) async {
    final ref = rides.doc(id);
    await db.runTransaction((transaction) async {
      final ride = (await transaction.get(ref)).data();
      if (ride == null || ride['status'] != expected) {
        throw StateError('A corrida mudou. Confira a situação atual.');
      }
      if (next == 'accepted') {
        if ((await transaction.get(active(uid))).exists) {
          throw StateError('Você já tem uma corrida ativa.');
        }
        transaction.set(active(uid), {'rideId': id});
      }
      if (next == 'completed' || next == 'cancelled') {
        transaction.delete(active(ride['passengerId'] as String));
        final driver = ride['driverId'] as String?;
        if (driver != null) transaction.delete(active(driver));
      }
      transaction.update(ref, {
        'status': next,
        if (next == 'accepted') 'driverId': uid,
      });
    });
  }
}
