// Tests for ../firestore.rules. Run: npm test (starts the Firestore emulator).
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import {
  doc, getDoc, setDoc, updateDoc, deleteDoc, writeBatch, collection, addDoc,
  serverTimestamp, Timestamp, arrayUnion, arrayRemove, deleteField,
} from 'firebase/firestore';

const env = await initializeTestEnvironment({
  projectId: 'kameti-rules-test',
  firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
});

const db = (uid) => env.authenticatedContext(uid).firestore();
const anon = env.unauthenticatedContext().firestore();
let passed = 0;
let failed = 0;
async function test(name, fn) {
  try { await fn(); passed++; console.log('  ok  ', name); }
  catch (e) { failed++; console.log('  FAIL', name, '\n       ', e.message); }
}

function newCommittee(uid, n = 4) {
  return {
    name: 'Test Kameti',
    amount: 1000,
    frequency: 'monthly',
    payFrequency: 'monthly',
    cycleLabels: Array.from({ length: n }, (_, i) => `C${i}`),
    startDate: Timestamp.now(),
    createdAt: serverTimestamp(),
    adminUid: uid,
    memberUids: [uid],
    links: { '0': uid },
    writers: [],
    members: Array.from({ length: n }, (_, i) => ({ name: `M${i}`, isAdmin: i === 0, access: 'read' })),
    slots: Array.from({ length: n }, (_, i) => i),
    cells: {},
    payoutOrder: [0],
    membersCanChat: false,
    ended: false,
  };
}

const TOKEN_R = 'readtoken_aaaaaaaaaaaaaaaa';
const TOKEN_W = 'writetoken_bbbbbbbbbbbbbbbb';
const TOKEN_X = 'unusedtoken_cccccccccccccccc';

function join(uid, token, slot, write = false) {
  const f = db(uid);
  const b = writeBatch(f);
  b.update(doc(f, 'committees/c1'), {
    [`links.${slot}`]: uid,
    memberUids: arrayUnion(uid),
    ...(write ? { writers: arrayUnion(uid) } : {}),
    joinToken: token,
  });
  b.update(doc(f, `invites/${token}`), { used: true, usedBy: uid, usedAt: serverTimestamp() });
  return b.commit();
}

console.log('Committees');
await test('admin creates a committee with its first activity entry (app batch)', async () => {
  const f = db('admin');
  const b = writeBatch(f);
  b.set(doc(f, 'committees/c0'), newCommittee('admin'));
  b.set(doc(collection(f, 'committees/c0/activity')), { text: 'Committee created by {by}', args: { by: 'A' }, at: serverTimestamp(), byUid: 'admin' });
  await assertSucceeds(b.commit());
});
await test('outsider cannot add activity to a new committee', async () => {
  const f = db('eve');
  await assertFails(addDoc(collection(f, 'committees/c0/activity'), { text: 'x', args: {}, at: serverTimestamp(), byUid: 'eve' }));
});
await test('admin creates a committee', () =>
  assertSucceeds(setDoc(doc(db('admin'), 'committees/c1'), newCommittee('admin'))));
await test('cannot create a committee for someone else', () =>
  assertFails(setDoc(doc(db('eve'), 'committees/c2'), newCommittee('admin'))));
await test('cannot create with extra linked members', () =>
  assertFails(setDoc(doc(db('eve'), 'committees/c3'), { ...newCommittee('eve'), memberUids: ['eve', 'bob'] })));
await test('signed-out user cannot read', () => assertFails(getDoc(doc(anon, 'committees/c1'))));
await test('outsider cannot read', () => assertFails(getDoc(doc(db('eve'), 'committees/c1'))));
await test('admin reads', () => assertSucceeds(getDoc(doc(db('admin'), 'committees/c1'))));
await test('admin marks a payment', () =>
  assertSucceeds(updateDoc(doc(db('admin'), 'committees/c1'), { 'cells.1_0': { s: 'paid', k: 1 } })));
await test('outsider cannot mark a payment', () =>
  assertFails(updateDoc(doc(db('eve'), 'committees/c1'), { 'cells.1_0': { s: 'overdue', k: 0 } })));
await test('admin cannot make themselves someone else / change links', () =>
  assertFails(updateDoc(doc(db('admin'), 'committees/c1'), { 'links.2': 'eve' })));
await test('admin cannot add memberUids directly', () =>
  assertFails(updateDoc(doc(db('admin'), 'committees/c1'), { memberUids: arrayUnion('eve') })));

console.log('Draw');
await test('admin spins one more position', () =>
  assertSucceeds(updateDoc(doc(db('admin'), 'committees/c1'), { payoutOrder: [0, 2], lastDraw: { seq: 1, kind: 'spin', start: 1, at: serverTimestamp() } })));
await test('a drawn position cannot be changed by a partial order', () =>
  assertFails(updateDoc(doc(db('admin'), 'committees/c1'), { payoutOrder: [0, 3] })));
await test('cannot append someone already drawn', () =>
  assertFails(updateDoc(doc(db('admin'), 'committees/c1'), { payoutOrder: [0, 2, 2] })));
await test('cannot append an invalid slot', () =>
  assertFails(updateDoc(doc(db('admin'), 'committees/c1'), { payoutOrder: [0, 2, 9] })));
await test('cannot use a full order with duplicates', () =>
  assertFails(updateDoc(doc(db('admin'), 'committees/c1'), { payoutOrder: [0, 2, 2, 1] })));

console.log('Invites and joining');
await test('outsider cannot create an invite', () =>
  assertFails(setDoc(doc(db('eve'), `invites/${TOKEN_X}`), { committeeId: 'c1', member: 1, access: 'read', createdBy: 'eve', createdAt: serverTimestamp(), used: false })));
await test('admin creates a read invite', () =>
  assertSucceeds(setDoc(doc(db('admin'), `invites/${TOKEN_R}`), { committeeId: 'c1', member: 1, access: 'read', createdBy: 'admin', createdAt: serverTimestamp(), used: false })));
await test('admin creates a write invite', () =>
  assertSucceeds(setDoc(doc(db('admin'), `invites/${TOKEN_W}`), { committeeId: 'c1', member: 2, access: 'write', createdBy: 'admin', createdAt: serverTimestamp(), used: false })));
await test('admin creates an unused invite for slot 3', () =>
  assertSucceeds(setDoc(doc(db('admin'), `invites/${TOKEN_X}`), { committeeId: 'c1', member: 3, access: 'read', createdBy: 'admin', createdAt: serverTimestamp(), used: false })));
await test('joining the wrong slot with a token fails', () => assertFails(join('bob', TOKEN_R, 3)));
await test('bob joins with the read invite', () => assertSucceeds(join('bob', TOKEN_R, 1)));
await test('bob can now read', () => assertSucceeds(getDoc(doc(db('bob'), 'committees/c1'))));
await test('a used invite cannot be used again', () => assertFails(join('eve', TOKEN_R, 1)));
await test('read member cannot mark payments', () =>
  assertFails(updateDoc(doc(db('bob'), 'committees/c1'), { 'cells.1_1': { s: 'paid', k: 1 } })));
await test('read member cannot change the draw', () =>
  assertFails(updateDoc(doc(db('bob'), 'committees/c1'), { payoutOrder: [0, 2, 1] })));
await test('read member cannot give themselves write', () =>
  assertFails(updateDoc(doc(db('bob'), 'committees/c1'), { writers: arrayUnion('bob') })));
await test('cindy joins with the write invite', () => assertSucceeds(join('cindy', TOKEN_W, 2, true)));

console.log('One-time write');
await test('writer cannot edit without giving up the write', () =>
  assertFails(updateDoc(doc(db('cindy'), 'committees/c1'), { 'cells.2_1': { s: 'paid', k: 1 } })));
await test('writer cannot rename the committee', () =>
  assertFails(updateDoc(doc(db('cindy'), 'committees/c1'), { name: 'Mine', writers: arrayRemove('cindy') })));
await test('writer edits a payment once', async () => {
  const f = db('cindy');
  const b = writeBatch(f);
  b.update(doc(f, 'committees/c1'), { 'cells.2_1': { s: 'paid', k: 1 }, writers: arrayRemove('cindy') });
  b.set(doc(collection(f, 'committees/c1/activity')), { text: 'x', args: {}, at: serverTimestamp(), byUid: 'cindy' });
  await assertSucceeds(b.commit());
});
await test('second edit is refused', () =>
  assertFails(updateDoc(doc(db('cindy'), 'committees/c1'), { 'cells.2_2': { s: 'paid', k: 1 } })));

console.log('Chat');
const msg = (uid, isAdmin, text = 'hello') => ({ senderUid: uid, senderName: uid, senderIsAdmin: isAdmin, text, at: serverTimestamp() });
await test('admin sends a message', () => assertSucceeds(addDoc(collection(db('admin'), 'committees/c1/messages'), msg('admin', true))));
await test('member cannot send while chat is admin-only', () => assertFails(addDoc(collection(db('bob'), 'committees/c1/messages'), msg('bob', false))));
await test('admin opens chat to members', () => assertSucceeds(updateDoc(doc(db('admin'), 'committees/c1'), { membersCanChat: true })));
await test('member sends a message', () => assertSucceeds(addDoc(collection(db('bob'), 'committees/c1/messages'), msg('bob', false))));
await test('member cannot pose as admin', () => assertFails(addDoc(collection(db('bob'), 'committees/c1/messages'), msg('bob', true))));
await test('member cannot send as someone else', () => assertFails(addDoc(collection(db('bob'), 'committees/c1/messages'), msg('admin', false))));
await test('outsider cannot send', () => assertFails(addDoc(collection(db('eve'), 'committees/c1/messages'), msg('eve', false))));
await test('outsider cannot read chat', () => assertFails(getDoc(doc(db('eve'), 'committees/c1/messages/x'))));
await test('member cannot write activity', () => assertFails(addDoc(collection(db('bob'), 'committees/c1/activity'), { text: 'fake', args: {}, at: serverTimestamp(), byUid: 'bob' })));

console.log('Leaving and deleting');
await test('member cannot remove someone else', () =>
  assertFails(updateDoc(doc(db('bob'), 'committees/c1'), { 'links.2': deleteField(), memberUids: arrayRemove('cindy'), leaveSlot: '2' })));
await test('member leaves (account deletion)', () =>
  assertSucceeds(updateDoc(doc(db('bob'), 'committees/c1'), { 'links.1': deleteField(), memberUids: arrayRemove('bob'), writers: arrayRemove('bob'), leaveSlot: '1' })));
await test('after leaving, no access', () => assertFails(getDoc(doc(db('bob'), 'committees/c1'))));
await test('member cannot delete the committee', () => assertFails(deleteDoc(doc(db('cindy'), 'committees/c1'))));
await test('admin full manual reorder', () =>
  assertSucceeds(updateDoc(doc(db('admin'), 'committees/c1'), { payoutOrder: [0, 2, 3, 1] })));
await test('admin ends the committee', () => assertSucceeds(updateDoc(doc(db('admin'), 'committees/c1'), { ended: true })));
await test('ended committee cannot be edited', () =>
  assertFails(updateDoc(doc(db('admin'), 'committees/c1'), { 'cells.1_1': { s: 'paid', k: 1 } })));
await test('nobody can join an ended committee', () => assertFails(join('dan', TOKEN_X, 3)));
await test('admin deletes the committee', () => assertSucceeds(deleteDoc(doc(db('admin'), 'committees/c1'))));

console.log('Users');
await test('user writes own profile', () => assertSucceeds(setDoc(doc(db('bob'), 'users/bob'), { name: 'Bob', email: 'b@x.com', createdAt: serverTimestamp() })));
await test('cannot read another profile', () => assertFails(getDoc(doc(db('eve'), 'users/bob'))));
await test('user deletes own profile', () => assertSucceeds(deleteDoc(doc(db('bob'), 'users/bob'))));

await env.cleanup();
console.log(`\n${passed} passed, ${failed} failed`);
process.exit(failed ? 1 : 0);
