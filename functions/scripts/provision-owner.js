// Run with Application Default Credentials; never copy credentials into Flutter.
const {initializeApp}=require('firebase-admin/app');
const {getFirestore}=require('firebase-admin/firestore');
const {getAuth}=require('firebase-admin/auth');
initializeApp();
(async()=>{const uid=process.argv[2];if(!uid)throw Error('Usage: node scripts/provision-owner.js OWNER_UID');await getAuth().getUser(uid);await getFirestore().doc('private/owner').set({uid});console.log('Owner access configured. Set the same OWNER_UID in functions environment and Flutter configuration.');})();
