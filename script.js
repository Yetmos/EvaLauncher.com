import { initializeApp } from "https://www.gstatic.com/firebasejs/12.15.0/firebase-app.js";
import { getAnalytics, isSupported } from "https://www.gstatic.com/firebasejs/12.15.0/firebase-analytics.js";

const firebaseConfig = {
  apiKey: "AIzaSyCAolFEKgPm5INJ6eAd4KkvWW4aqzJbzto",
  authDomain: "evalauncher-11359.firebaseapp.com",
  projectId: "evalauncher-11359",
  storageBucket: "evalauncher-11359.firebasestorage.app",
  messagingSenderId: "785495162676",
  appId: "1:785495162676:web:49bafe481f338f1b212f61",
  measurementId: "G-QX7836CDLZ"
};

const app = initializeApp(firebaseConfig);

isSupported().then((supported) => {
  if (supported) {
    getAnalytics(app);
  }
});
