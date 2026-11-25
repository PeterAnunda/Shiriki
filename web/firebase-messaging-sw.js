// Receives push notifications for the Shiriki web app while it's closed or in the background.
importScripts('https://www.gstatic.com/firebasejs/10.14.1/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.14.1/firebase-messaging-compat.js');

firebase.initializeApp({
  apiKey: 'AIzaSyCyt1cq5wyUcRysZxFAEGGZJ-rmq6dyhv0',
  authDomain: 'shiriki-app-c28a7.firebaseapp.com',
  projectId: 'shiriki-app-c28a7',
  storageBucket: 'shiriki-app-c28a7.firebasestorage.app',
  messagingSenderId: '297368053337',
  appId: '1:297368053337:web:1dd74d04189ad866da3348',
});

// Notifications with a title and body are shown by the browser automatically
firebase.messaging();
