const { test, before, after } = require("node:test");
const fs = require("node:fs");
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require("@firebase/rules-unit-testing");
const {
  doc,
  getDoc,
  setDoc,
  collection,
  getDocs,
} = require("firebase/firestore");
let env;
before(async () => {
  env = await initializeTestEnvironment({
    projectId: "demo-genuis",
    firestore: {
      host: "127.0.0.1",
      port: 8080,
      rules: fs.readFileSync("../firestore.rules", "utf8"),
    },
  });
  await env.withSecurityRulesDisabled(async (c) => {
    await setDoc(doc(c.firestore(), "private/owner"), { uid: "teacher" });
    await setDoc(doc(c.firestore(), "students/s1"), { name: "اختبار" });
  });
});
after(async () => env?.cleanup());
test("anonymous access is denied", async () =>
  assertFails(
    getDoc(doc(env.unauthenticatedContext().firestore(), "students/s1")),
  ));
test("another authenticated account is denied", async () =>
  assertFails(
    getDoc(
      doc(env.authenticatedContext("stranger").firestore(), "students/s1"),
    ),
  ));
test("teacher can read students", async () =>
  assertSucceeds(
    getDoc(doc(env.authenticatedContext("teacher").firestore(), "students/s1")),
  ));
test("teacher can write school collections on free Spark path", async () => {
  for (const name of [
    "pointBalances",
    "pointTransactions",
    "activities",
    "students",
  ])
    await assertSucceeds(
      setDoc(
        doc(env.authenticatedContext("teacher").firestore(), name + "/forged"),
        { balance: 999 },
      ),
    );
});
test("teacher cannot write private server metadata", async () =>
  assertFails(
    setDoc(
      doc(env.authenticatedContext("teacher").firestore(), "private/forged"),
      { uid: "attacker" },
    ),
  ));
test("stranger cannot write school collections", async () =>
  assertFails(
    setDoc(
      doc(env.authenticatedContext("stranger").firestore(), "students/forged"),
      { name: "x" },
    ),
  ));
test("teacher cannot read private server metadata", async () =>
  assertFails(
    getDoc(
      doc(env.authenticatedContext("teacher").firestore(), "private/owner"),
    ),
  ));
test("teacher list reads allowed", async () =>
  assertSucceeds(
    getDocs(
      collection(env.authenticatedContext("teacher").firestore(), "students"),
    ),
  ));
test('maintenance blocks teacher reads until recovery completes',async()=>{
 await env.withSecurityRulesDisabled(async c=>setDoc(doc(c.firestore(),'private/maintenance'),{active:true}));
 await assertFails(getDoc(doc(env.authenticatedContext('teacher').firestore(),'students/s1')));
 await env.withSecurityRulesDisabled(async c=>setDoc(doc(c.firestore(),'private/maintenance'),{active:false}));
 await assertSucceeds(getDoc(doc(env.authenticatedContext('teacher').firestore(),'students/s1')));
});
