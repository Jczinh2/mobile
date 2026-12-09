const { before, after, beforeEach, test } = require('node:test');
const { readFileSync } = require('node:fs');
const { resolve } = require('node:path');
const { initializeTestEnvironment, assertSucceeds, assertFails } = require('@firebase/rules-unit-testing');
const {
  GeoPoint, collection, doc, getDoc, getDocs, query, serverTimestamp, setDoc,
  updateDoc, where, writeBatch,
} = require('firebase/firestore');

let env;
before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-brasil-mobilidade',
    firestore: { rules: readFileSync(resolve(__dirname, '../../firestore.rules'), 'utf8') },
  });
});
after(async () => env?.cleanup());
beforeEach(async () => {
  await env.clearFirestore();
  for (const [uid, role, vehicle] of [
    ['passenger', 'passenger', null],
    ['other', 'passenger', null],
    ['motorcycle', 'driver', 'Moto'],
    ['second', 'driver', 'Moto'],
    ['car', 'driver', 'Carro'],
  ]) {
    const db = client(uid);
    await assertSucceeds(setDoc(doc(db, 'profiles', uid), { role, vehicle }));
  }
});

const client = (uid, claims) => env.authenticatedContext(uid, claims).firestore();
const ride = (db, id = 'first') => doc(db, 'rides', id);
const lock = (db, uid) => doc(db, 'activeRides', uid);
const details = db => doc(db, 'rides/first/private/details');
const rates = db => doc(db, 'settings/rates');

function request(db, { id = 'first', vehicle = 'Moto', price = 12 } = {}) {
  const batch = writeBatch(db);
  batch.set(ride(db, id), {
    passengerId: 'passenger', driverId: null, status: 'requested', vehicle, payment: 'Pix',
    km: 5, minutes: 10, price, commission: 15, createdAt: serverTimestamp(),
  });
  batch.set(doc(db, 'rides', id, 'private', 'details'), {
    origin: 'Centro', destination: 'Bairro', pickup: new GeoPoint(-17.85, -41.5),
  });
  batch.set(lock(db, 'passenger'), { rideId: id });
  return batch.commit();
}

function accept(db, uid) {
  const batch = writeBatch(db);
  batch.update(ride(db), { status: 'accepted', driverId: uid });
  batch.set(lock(db, uid), { rideId: 'first' });
  return batch.commit();
}

function finish(db, status, driver) {
  const batch = writeBatch(db);
  batch.update(ride(db), { status });
  batch.delete(lock(db, 'passenger'));
  if (driver) batch.delete(lock(db, driver));
  return batch.commit();
}

test('aplica o perfil e a custom claim de administração', async () => {
  const outsider = client('outsider');
  await assertFails(setDoc(doc(outsider, 'profiles', 'outsider'), { role: 'admin', vehicle: null }));
  const passenger = client('passenger');
  await assertFails(updateDoc(doc(passenger, 'profiles', 'passenger'), { role: 'driver', vehicle: 'Moto' }));
  await assertFails(setDoc(rates(passenger), { moto: 2, car: 3, commission: 15 }));
  const admin = client('admin', { admin: true });
  await assertFails(setDoc(rates(admin), { moto: 10, car: 3, commission: 15 }));
  await assertSucceeds(setDoc(rates(admin), { moto: 2, car: 3, commission: 15 }));
  await assertFails(request(passenger));
  await assertSucceeds(request(passenger, { price: 14.5 }));
  await assertSucceeds(getDocs(collection(admin, 'rides')));
  await assertFails(getDoc(details(admin)));
});

test('restringe ofertas por veículo e reserva o GPS aos participantes', async () => {
  const passenger = client('passenger');
  const motorcycle = client('motorcycle');
  const car = client('car');
  await assertFails(request(passenger, { price: 1 }));
  await assertSucceeds(request(passenger));
  await assertFails(request(passenger, { id: 'second' }));
  const offers = query(collection(motorcycle, 'rides'), where('status', '==', 'requested'), where('vehicle', '==', 'Moto'));
  const available = await assertSucceeds(getDocs(offers));
  if (available.size !== 1) throw new Error('Oferta de moto ausente');
  await assertFails(getDocs(collection(motorcycle, 'rides')));
  await assertFails(getDoc(ride(car)));
  await assertFails(getDoc(ride(client('other'))));
  await assertFails(getDoc(ride(env.unauthenticatedContext().firestore())));
  await assertFails(getDoc(details(motorcycle)));
  await assertFails(accept(car, 'car'));
  await assertSucceeds(accept(motorcycle, 'motorcycle'));
  await assertFails(accept(client('second'), 'second'));
  await assertSucceeds(getDoc(details(motorcycle)));
  await assertSucceeds(getDoc(details(passenger)));
  await assertFails(updateDoc(details(passenger), {
    driverLocation: new GeoPoint(-17.85, -41.5), driverLocationAt: serverTimestamp(),
  }));
  await assertSucceeds(updateDoc(details(motorcycle), {
    driverLocation: new GeoPoint(-17.85, -41.5), driverLocationAt: serverTimestamp(),
  }));
  await assertFails(finish(motorcycle, 'completed', 'motorcycle'));
  await assertSucceeds(updateDoc(ride(motorcycle), { status: 'underway' }));
  await assertFails(finish(passenger, 'cancelled', 'motorcycle'));
  await assertSucceeds(finish(motorcycle, 'completed', 'motorcycle'));
  await assertSucceeds(getDocs(query(collection(motorcycle, 'rides'), where('driverId', '==', 'motorcycle'))));
  await assertSucceeds(getDocs(query(collection(passenger, 'rides'), where('passengerId', '==', 'passenger'))));
  await assertFails(updateDoc(details(motorcycle), {
    driverLocation: new GeoPoint(-17.85, -41.5), driverLocationAt: serverTimestamp(),
  }));
  await assertSucceeds(request(passenger, { id: 'second' }));
});

test('passageiro cancela uma corrida de carro aceita e libera os dois perfis', async () => {
  const passenger = client('passenger');
  const car = client('car');
  await assertSucceeds(request(passenger, { vehicle: 'Carro', price: 17.5 }));
  await assertSucceeds(accept(car, 'car'));
  await assertFails(updateDoc(ride(passenger), { status: 'cancelled' }));
  await assertSucceeds(finish(passenger, 'cancelled', 'car'));
  const active = await assertSucceeds(getDoc(lock(car, 'car')));
  if (active.exists()) throw new Error('Motorista ainda associado a corrida cancelada');
});
