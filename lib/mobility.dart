import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import 'demo.dart' show DemoButton;
import 'trip_data.dart';

class StatusScreen extends StatelessWidget {
  const StatusScreen(this.message, {super.key, this.signedIn = false});

  final String message;
  final bool signedIn;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: signedIn ? AppBar(actions: const [SignOutButton()]) : null,
        body: Center(child: Text(message)),
      );
}

class SignOutButton extends StatelessWidget {
  const SignOutButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Sair',
        onPressed: () => FirebaseAuth.instance.signOut(),
        icon: const Icon(Icons.logout),
      );
}

Future<void> runAction(
    BuildContext context, Future<void> Function() action) async {
  try {
    await action();
  } on FirebaseAuthException catch (error) {
    final message = switch (error.code) {
      'email-already-in-use' => 'Este e-mail já está cadastrado.',
      'invalid-email' => 'Informe um e-mail válido.',
      'weak-password' => 'Informe uma senha com pelo menos seis caracteres.',
      'network-request-failed' => 'Falha de conexão. Tente novamente.',
      _ => 'Não foi possível autenticar. Confira seus dados e tente novamente.',
    };
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  } catch (error) {
    if (context.mounted) {
      final message = error is StateError
          ? error.message.toString()
          : 'Não foi possível concluir a operação. Tente novamente.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }
}

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool register = false;
  bool busy = false;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    setState(() => busy = true);
    await runAction(context, () async {
      final auth = FirebaseAuth.instance;
      if (register) {
        await auth.createUserWithEmailAndPassword(
          email: email.text.trim(),
          password: password.text,
        );
      } else {
        await auth.signInWithEmailAndPassword(
          email: email.text.trim(),
          password: password.text,
        );
      }
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Brasil Mobilidade')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              TextField(
                controller: email,
                decoration: const InputDecoration(labelText: 'E-mail'),
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
              ),
              TextField(
                controller: password,
                decoration: const InputDecoration(labelText: 'Senha'),
                obscureText: true,
              ),
              const SizedBox(height: 16),
              FilledButton(
                  onPressed: busy ? null : submit,
                  child: Text(register ? 'Criar conta' : 'Entrar')),
              TextButton(
                onPressed:
                    busy ? null : () => setState(() => register = !register),
                child: Text(register
                    ? 'Já tenho conta'
                    : 'Criar conta de passageiro ou motorista'),
              ),
              const DemoButton(),
            ],
          ),
        ),
      );
}

class SessionScreen extends StatefulWidget {
  const SessionScreen({super.key, required this.user});

  final User user;

  @override
  State<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends State<SessionScreen> {
  final store = TripData();
  late final token = widget.user.getIdTokenResult();
  bool busy = false;
  String role = 'passenger';
  String vehicle = 'Moto';

  Widget chooseProfile() => Scaffold(
        appBar: AppBar(
            title: const Text('Escolher perfil'),
            actions: const [SignOutButton()]),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            DropdownButtonFormField<String>(
              value: role,
              decoration: const InputDecoration(labelText: 'Perfil'),
              items: const [
                DropdownMenuItem(value: 'passenger', child: Text('Passageiro')),
                DropdownMenuItem(value: 'driver', child: Text('Motorista')),
              ],
              onChanged: busy ? null : (value) => setState(() => role = value!),
            ),
            if (role == 'driver')
              vehiclePicker(vehicle,
                  busy ? null : (value) => setState(() => vehicle = value!)),
            FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      setState(() => busy = true);
                      await runAction(
                          context,
                          () => store.profile(widget.user.uid).set({
                                'role': role,
                                'vehicle': role == 'driver' ? vehicle : null,
                              }));
                      if (mounted) setState(() => busy = false);
                    },
              child: const Text('Salvar perfil'),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) => FutureBuilder<IdTokenResult>(
        future: token,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const StatusScreen('Sessão indisponível.', signedIn: true);
          }
          if (!snapshot.hasData) {
            return const StatusScreen('Carregando sessão…');
          }
          if (snapshot.data!.claims?['admin'] == true) {
            return AdminScreen(store: store);
          }
          return StreamBuilder<DocumentSnapshot<Data>>(
            stream: store.profile(widget.user.uid).snapshots(),
            builder: (context, profile) {
              if (profile.hasError) {
                return const StatusScreen('Perfil indisponível.',
                    signedIn: true);
              }
              if (!profile.hasData) {
                return const StatusScreen('Carregando perfil…');
              }
              final data = profile.data!.data();
              if (data == null) return chooseProfile();
              return RideScreen(store: store, user: widget.user, profile: data);
            },
          );
        },
      );
}

Widget vehiclePicker(String selected, ValueChanged<String?>? onChanged) =>
    DropdownButtonFormField<String>(
      value: selected,
      decoration: const InputDecoration(labelText: 'Veículo'),
      items: const [
        DropdownMenuItem(value: 'Moto', child: Text('Brasil Moto')),
        DropdownMenuItem(value: 'Carro', child: Text('Brasil Carro')),
      ],
      onChanged: onChanged,
    );

Future<GeoPoint> readLocation() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw StateError('Ative a localização do aparelho.');
  }
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission != LocationPermission.whileInUse &&
      permission != LocationPermission.always) {
    throw StateError(
        'Permita o acesso à localização nas configurações do aparelho.');
  }
  final position = await Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.high,
      timeLimit: Duration(seconds: 20),
    ),
  );
  return GeoPoint(position.latitude, position.longitude);
}

List<Ride> newestFirst(List<Ride> rides) => [...rides]..sort((a, b) {
    final first = a.data()['createdAt'] as Timestamp?;
    final second = b.data()['createdAt'] as Timestamp?;
    return (second?.millisecondsSinceEpoch ?? 0)
        .compareTo(first?.millisecondsSinceEpoch ?? 0);
  });

class RideScreen extends StatefulWidget {
  const RideScreen(
      {super.key,
      required this.store,
      required this.user,
      required this.profile});

  final TripData store;
  final User user;
  final Data profile;

  @override
  State<RideScreen> createState() => _RideScreenState();
}

class _RideScreenState extends State<RideScreen> {
  late final ownRides = widget.store
      .own(widget.user.uid, widget.profile['role'] as String)
      .snapshots();
  late final offers = driver
      ? widget.store.offers(widget.profile['vehicle'] as String).snapshots()
      : null;
  late final rates = widget.store.rates.snapshots();
  final origin = TextEditingController();
  final destination = TextEditingController();
  final distance = TextEditingController(text: '5');
  final duration = TextEditingController(text: '10');
  bool online = false;
  bool busy = false;
  String vehicle = 'Moto';
  String payment = 'Pix';

  bool get driver => widget.profile['role'] == 'driver';

  @override
  void dispose() {
    for (final controller in [origin, destination, distance, duration]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> perform(Future<void> Function() work) async {
    if (busy) return;
    setState(() => busy = true);
    await runAction(context, work);
    if (mounted) setState(() => busy = false);
  }

  Widget field(String label, TextEditingController controller,
          {bool numeric = false}) =>
      TextField(
        controller: controller,
        enabled: !busy,
        maxLength: numeric ? null : 160,
        keyboardType: numeric
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.streetAddress,
        decoration: InputDecoration(labelText: label),
        onChanged: (_) => setState(() {}),
      );

  Widget requestForm() => StreamBuilder<DocumentSnapshot<Data>>(
        stream: rates,
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Text('Tarifas indisponíveis.');
          if (!snapshot.hasData) return const Text('Carregando tarifas…');
          final current = Rates.from(snapshot.data!.data());
          final km = double.tryParse(distance.text.replaceAll(',', '.'));
          final minutes = double.tryParse(duration.text.replaceAll(',', '.'));
          final valid = km != null &&
              km >= 0.000001 &&
              km <= 500 &&
              minutes != null &&
              minutes >= 0 &&
              minutes <= 600;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Para onde vamos?'),
              field('Embarque', origin),
              field('Destino', destination),
              field('Distância estimada (km)', distance, numeric: true),
              field('Tempo estimado (min)', duration, numeric: true),
              vehiclePicker(vehicle,
                  busy ? null : (value) => setState(() => vehicle = value!)),
              DropdownButtonFormField<String>(
                value: payment,
                decoration:
                    const InputDecoration(labelText: 'Forma de pagamento'),
                items: ['Pix', 'Dinheiro', 'Cartão']
                    .map((item) =>
                        DropdownMenuItem(value: item, child: Text(item)))
                    .toList(),
                onChanged:
                    busy ? null : (value) => setState(() => payment = value!),
              ),
              if (valid)
                Text(
                    'Estimativa: ${money(current.estimate(vehicle, km, minutes))}'),
              FilledButton(
                onPressed: busy ||
                        !valid ||
                        origin.text.trim().isEmpty ||
                        destination.text.trim().isEmpty
                    ? null
                    : () => perform(() async {
                          final pickup = await readLocation();
                          await widget.store.request(
                            user: widget.user,
                            origin: origin.text.trim(),
                            destination: destination.text.trim(),
                            vehicle: vehicle,
                            payment: payment,
                            km: km,
                            minutes: minutes,
                            location: pickup,
                          );
                        }),
                child: const Text('Usar GPS e solicitar corrida'),
              ),
            ],
          );
        },
      );

  Widget actions(Ride ride) {
    final status = ride.data()['status'] as String;
    final transition = switch ((driver, status)) {
      (true, 'accepted') => ('Confirmar embarque', 'underway'),
      (true, 'underway') => ('Finalizar corrida', 'completed'),
      (false, 'requested' || 'accepted') => ('Cancelar corrida', 'cancelled'),
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (transition != null)
          FilledButton(
            onPressed: busy
                ? null
                : () => perform(() => widget.store
                    .advance(ride.id, status, transition.$2, widget.user.uid)),
            child: Text(transition.$1),
          ),
        if (driver && (status == 'accepted' || status == 'underway'))
          OutlinedButton(
            onPressed: busy
                ? null
                : () => perform(() async {
                      final point = await readLocation();
                      await widget.store.details(ride.id).update({
                        'driverLocation': point,
                        'driverLocationAt': FieldValue.serverTimestamp(),
                      });
                    }),
            child: const Text('Compartilhar localização atual'),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: const Text('Brasil Mobilidade'),
            actions: const [SignOutButton()]),
        body: StreamBuilder<QuerySnapshot<Data>>(
          stream: ownRides,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Center(child: Text('Corridas indisponíveis.'));
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final rides = newestFirst(snapshot.data!.docs);
            final active = rides
                .where((ride) => isActive(ride.data()['status'] as String))
                .toList();
            final history = rides
                .where((ride) => !isActive(ride.data()['status'] as String));
            final earnings = history
                .where((ride) => ride.data()['status'] == 'completed')
                .fold<double>(
                  0,
                  (total, ride) =>
                      total +
                      (ride.data()['price'] as num) *
                          (1 - (ride.data()['commission'] as num) / 100),
                );
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text('Teófilo Otoni • MG'),
                if (driver) ...[
                  SwitchListTile(
                    title: const Text('Disponível para corridas'),
                    value: online,
                    onChanged: active.isNotEmpty || busy
                        ? null
                        : (value) => setState(() => online = value),
                  ),
                  Text('Ganhos estimados: ${money(earnings)}'),
                  if (online && active.isEmpty)
                    StreamBuilder<QuerySnapshot<Data>>(
                      stream: offers,
                      builder: (context, requests) {
                        if (requests.hasError) {
                          return const Text('Solicitações indisponíveis.');
                        }
                        if (!requests.hasData) {
                          return const LinearProgressIndicator();
                        }
                        final available = newestFirst(requests.data!.docs);
                        if (available.isEmpty) {
                          return const Text('Nenhuma solicitação disponível.');
                        }
                        return Column(children: [
                          for (final ride in available)
                            RideCard(
                              ride: ride,
                              action: FilledButton(
                                onPressed: busy
                                    ? null
                                    : () => perform(() => widget.store.advance(
                                        ride.id,
                                        'requested',
                                        'accepted',
                                        widget.user.uid)),
                                child: const Text('Aceitar corrida'),
                              ),
                            ),
                        ]);
                      },
                    ),
                ] else if (active.isEmpty)
                  requestForm(),
                for (final ride in active)
                  RideCard(
                      ride: ride,
                      details: widget.store.details(ride.id),
                      action: actions(ride)),
                const SizedBox(height: 16),
                const Text('Histórico'),
                if (history.isEmpty) const Text('Nenhuma viagem no histórico.'),
                for (final ride in history)
                  RideCard(ride: ride, details: widget.store.details(ride.id)),
              ],
            );
          },
        ),
      );
}

class RideCard extends StatefulWidget {
  const RideCard({super.key, required this.ride, this.details, this.action});

  final Ride ride;
  final DocumentReference<Data>? details;
  final Widget? action;

  @override
  State<RideCard> createState() => _RideCardState();
}

class _RideCardState extends State<RideCard> {
  Stream<DocumentSnapshot<Data>>? details;

  @override
  void initState() {
    super.initState();
    details = widget.details?.snapshots();
  }

  @override
  void didUpdateWidget(covariant RideCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.details != widget.details) {
      details = widget.details?.snapshots();
    }
  }

  String coordinates(GeoPoint point) =>
      '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}';

  @override
  Widget build(BuildContext context) {
    final data = widget.ride.data();
    final date = (data['createdAt'] as Timestamp?)?.toDate().toLocal();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${data['vehicle']} • ${money(data['price'] as num)}'),
            Text(
                '${statusLabel(data['status'] as String)} • ${data['payment']}'),
            Text('${data['km']} km • ${data['minutes']} min estimados'),
            if (date != null)
              Text(MaterialLocalizations.of(context).formatCompactDate(date)),
            if (details != null)
              StreamBuilder<DocumentSnapshot<Data>>(
                stream: details,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Text('Detalhes indisponíveis.');
                  }
                  final trip = snapshot.data?.data();
                  if (trip == null) return const SizedBox.shrink();
                  final location = trip['driverLocation'] as GeoPoint?;
                  final locationAt = (trip['driverLocationAt'] as Timestamp?)
                      ?.toDate()
                      .toLocal();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${trip['origin']} → ${trip['destination']}'),
                      if (isActive(data['status'] as String)) ...[
                        Text(
                            'GPS do embarque: ${coordinates(trip['pickup'] as GeoPoint)}'),
                        if (location != null)
                          Text('GPS do motorista: ${coordinates(location)}'),
                        if (locationAt != null)
                          Text(
                              'Atualizado às ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(locationAt))}'),
                      ],
                    ],
                  );
                },
              ),
            if (widget.action != null) widget.action!,
          ],
        ),
      ),
    );
  }
}

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key, required this.store});

  final TripData store;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  late final rides = widget.store.rides.snapshots();
  late final rates = widget.store.rates.snapshots();
  final commission = TextEditingController();
  final moto = TextEditingController();
  final car = TextEditingController();
  bool saving = false;

  @override
  void dispose() {
    commission.dispose();
    moto.dispose();
    car.dispose();
    super.dispose();
  }

  Future<void> save() async {
    final percent = int.tryParse(commission.text);
    final motoRate = double.tryParse(moto.text.replaceAll(',', '.'));
    final carRate = double.tryParse(car.text.replaceAll(',', '.'));
    if (percent == null ||
        percent < 0 ||
        percent > 30 ||
        motoRate == null ||
        !motoRate.isFinite ||
        motoRate < .5 ||
        motoRate > 5 ||
        carRate == null ||
        !carRate.isFinite ||
        carRate < .5 ||
        carRate > 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text(
                'Informe comissão de 0 a 30% e tarifas entre 0,50 e 5,00 reais.')),
      );
      return;
    }
    setState(() => saving = true);
    await runAction(context, () async {
      await widget.store.rates
          .set({'commission': percent, 'moto': motoRate, 'car': carRate});
      commission.clear();
      moto.clear();
      car.clear();
    });
    if (mounted) setState(() => saving = false);
  }

  Widget rateField(String label, TextEditingController controller) => TextField(
        controller: controller,
        enabled: !saving,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: const Text('Administração'),
            actions: const [SignOutButton()]),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            StreamBuilder<DocumentSnapshot<Data>>(
              stream: rates,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Text('Tarifas indisponíveis.');
                }
                if (!snapshot.hasData) return const LinearProgressIndicator();
                final current = Rates.from(snapshot.data!.data());
                return Text(
                    'Comissão: ${current.commission}% • Moto: ${money(current.moto)}/km • Carro: ${money(current.car)}/km');
              },
            ),
            rateField('Nova comissão (%)', commission),
            rateField('Nova tarifa de moto por km', moto),
            rateField('Nova tarifa de carro por km', car),
            FilledButton(
                onPressed: saving ? null : save,
                child: const Text('Salvar tarifas')),
            StreamBuilder<QuerySnapshot<Data>>(
              stream: rides,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Text('Corridas indisponíveis.');
                }
                if (!snapshot.hasData) return const LinearProgressIndicator();
                final all = newestFirst(snapshot.data!.docs);
                final completed =
                    all.where((ride) => ride.data()['status'] == 'completed');
                final revenue = completed.fold<double>(
                    0,
                    (total, ride) =>
                        total +
                        (ride.data()['price'] as num) *
                            (ride.data()['commission'] as num) /
                            100);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        'Corridas: ${all.length} • Concluídas: ${completed.length}'),
                    Text('Receita estimada: ${money(revenue)}'),
                    for (final ride in all) RideCard(ride: ride),
                  ],
                );
              },
            ),
          ],
        ),
      );
}
