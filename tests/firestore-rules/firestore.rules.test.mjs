import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import test, { after, before, beforeEach } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import { deleteDoc, doc, getDoc, setDoc } from 'firebase/firestore';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const rulesPath = path.resolve(__dirname, '../../firestore.rules');
const PROJECT_ID = 'healthflow-rules-test';

let testEnv;

function validUserProfile(uid, overrides = {}) {
  return {
    id: uid,
    full_name: 'Nguyen Van A',
    display_name: 'An',
    email: `${uid}@example.com`,
    height_cm: 170,
    weight_kg: 65,
    age: 22,
    birth_date: null,
    activity_level: 'moderate',
    daily_calorie_goal: 2100,
    health_goal: 'Giữ dáng',
    gender: 'male',
    target_weight_kg: 64,
    avatar_base64: null,
    onboarding_done: true,
    auth_provider: 'firebase',
    created_at: 1700000000000,
    updated_at: 1700000001000,
    ...overrides,
  };
}

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: {
      rules: fs.readFileSync(rulesPath, 'utf8'),
      host: '127.0.0.1',
      port: 8080,
    },
  });
});

beforeEach(async () => {
  await testEnv.clearFirestore();
});

after(async () => {
  await testEnv?.cleanup();
});

test('1. Unauthenticated user cannot read or write user data', async () => {
  const unauth = testEnv.unauthenticatedContext().firestore();
  await assertFails(getDoc(doc(unauth, 'users/alice')));
  await assertFails(setDoc(doc(unauth, 'users/alice'), validUserProfile('alice')));
  await assertFails(getDoc(doc(unauth, 'users/alice/health_metrics/m1')));
});

test('2. User A can read, write, and delete their own document', async () => {
  const alice = testEnv.authenticatedContext('alice').firestore();
  const ref = doc(alice, 'users/alice');
  await assertSucceeds(setDoc(ref, validUserProfile('alice')));
  const snap = await assertSucceeds(getDoc(ref));
  assert.equal(snap.data().full_name, 'Nguyen Van A');
  await assertSucceeds(deleteDoc(ref));
});

test('3. User A cannot read or write User B document', async () => {
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'users/bob'), validUserProfile('bob'));
  });
  const alice = testEnv.authenticatedContext('alice').firestore();
  await assertFails(getDoc(doc(alice, 'users/bob')));
  await assertFails(setDoc(doc(alice, 'users/bob'), validUserProfile('bob')));
  await assertFails(deleteDoc(doc(alice, 'users/bob')));
});

test('4. User A cannot access User B subcollections', async () => {
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'users/bob/health_metrics/m1'), { value: 120, updated_at: 100 });
    await setDoc(doc(db, 'users/bob/workout_logs/w1'), { updated_at: 100 });
    await setDoc(doc(db, 'users/bob/meal_entries/e1'), { updated_at: 100 });
    await setDoc(doc(db, 'users/bob/meta/settings'), { values: { theme: 'dark' }, updated_at: 100 });
  });
  const alice = testEnv.authenticatedContext('alice').firestore();
  await assertFails(getDoc(doc(alice, 'users/bob/health_metrics/m1')));
  await assertFails(setDoc(doc(alice, 'users/bob/workout_logs/w2'), { updated_at: 100 }));
  await assertFails(getDoc(doc(alice, 'users/bob/meal_entries/e1')));
  await assertFails(getDoc(doc(alice, 'users/bob/meta/settings')));
});

test('5. Unsupported collection paths and non-settings meta docs are denied', async () => {
  const alice = testEnv.authenticatedContext('alice').firestore();
  await assertFails(setDoc(doc(alice, 'users/alice/unknown_col/d1'), { a: 1 }));
  await assertFails(setDoc(doc(alice, 'users/alice/meta/other'), { values: {}, updated_at: 100 }));
  await assertFails(setDoc(doc(alice, 'admin/config'), { debug: true }));
  await assertFails(setDoc(doc(alice, 'support_feedback/f1'), { userId: 'alice', message: 'hi' }));
});

test('6. Forbidden auth fields and invalid profile field types are rejected', async () => {
  const alice = testEnv.authenticatedContext('alice').firestore();
  await assertFails(
    setDoc(
      doc(alice, 'users/alice'),
      validUserProfile('alice', { password_hash: 'should-never-be-stored' }),
    ),
  );
  await assertFails(
    setDoc(
      doc(alice, 'users/alice'),
      validUserProfile('alice', { gemini_api_key: 'leaked-key' }),
    ),
  );
  await assertFails(
    setDoc(
      doc(alice, 'users/alice'),
      validUserProfile('alice', { height_cm: '170' }),
    ),
  );
  await assertFails(
    setDoc(
      doc(alice, 'users/alice/health_metrics/m1'),
      { password_hash: 'forbidden', updated_at: 100 },
    ),
  );
});

test('7. Valid owner operations succeed across all supported subcollections', async () => {
  const alice = testEnv.authenticatedContext('alice').firestore();
  await assertSucceeds(setDoc(doc(alice, 'users/alice/health_metrics/m1'), { value: 72, updated_at: 100 }));
  await assertSucceeds(setDoc(doc(alice, 'users/alice/workout_logs/w1'), { name: 'Push-up', updated_at: 100 }));
  await assertSucceeds(setDoc(doc(alice, 'users/alice/custom_workout_plans/p1'), { name: 'Full Body', updated_at: 100 }));
  await assertSucceeds(setDoc(doc(alice, 'users/alice/workout_kv/goal'), { v: '4', updated_at: 100 }));
  await assertSucceeds(setDoc(doc(alice, 'users/alice/food_items/f1'), { name: 'Pho', updated_at: 100 }));
  await assertSucceeds(setDoc(doc(alice, 'users/alice/meal_entries/e1'), { calories: 400, updated_at: 100 }));
  await assertSucceeds(setDoc(doc(alice, 'users/alice/meal_combos/c1'), { name: 'Combo 1', updated_at: 100 }));
  await assertSucceeds(setDoc(doc(alice, 'users/alice/water_logs/wl1'), { amount_ml: 250, updated_at: 100 }));
  await assertSucceeds(setDoc(doc(alice, 'users/alice/nutrition_kv/cup'), { v: '250', updated_at: 100 }));
  await assertSucceeds(setDoc(doc(alice, 'users/alice/meta/settings'), { values: { theme: 'light' }, updated_at: 100 }));
});
