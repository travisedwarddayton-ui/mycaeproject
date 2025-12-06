/**
 * Google Auth Bridge - Pure JavaScript Implementation
 * 
 * This script provides a direct JavaScript interface for Google Sign-In
 * that bypasses Flutter's Firebase plugin platform channel.
 * 
 * Usage from Flutter:
 *   1. Call: window.googleAuthBridge.signIn()
 *   2. Returns: Promise with user data
 */

window.googleAuthBridge = {
  /**
   * Sign in with Google using Firebase REDIRECT (more reliable than popup)
   * Uses redirect flow to avoid popup blockers and internal errors
   */
  signIn: function() {
    console.log('🌐 Google Auth Bridge: Starting sign-in with REDIRECT...');
    console.log('   Using redirect instead of popup for better reliability');
    
    return new Promise((resolve, reject) => {
      // Check if Firebase is loaded
      if (typeof firebase === 'undefined') {
        console.error('❌ Firebase not loaded');
        reject(new Error('Firebase SDK not loaded'));
        return;
      }
      
      try {
        // Create Google Auth Provider
        const provider = new firebase.auth.GoogleAuthProvider();
        provider.addScope('email');
        provider.addScope('profile');
        
        console.log('🔍 Calling firebase.auth().signInWithRedirect()...');
        console.log('   This will redirect to Google sign-in page');
        
        // Trigger the redirect (doesn't return Promise with user data)
        firebase.auth().signInWithRedirect(provider)
          .then(() => {
            console.log('✅ Redirect initiated successfully');
            // The page will redirect now, so we resolve immediately
            // Result will be checked when page reloads
            resolve({ redirecting: true });
          })
          .catch(error => {
            console.error('❌ Firebase redirect error:', error);
            console.error('   Error code:', error.code);
            console.error('   Error message:', error.message);
            reject(new Error(error.message || 'Error de autenticación'));
          });
          
      } catch (error) {
        console.error('❌ Bridge error:', error);
        reject(error);
      }
    });
  },
  
  /**
   * Get redirect result after user returns from Google sign-in
   * Call this on page load to check if user just signed in
   */
  getRedirectResult: function() {
    console.log('🔍 Checking for redirect result...');
    
    return new Promise((resolve, reject) => {
      if (typeof firebase === 'undefined') {
        reject(new Error('Firebase SDK not loaded'));
        return;
      }
      
      firebase.auth().getRedirectResult()
        .then(result => {
          if (result.user) {
            const user = result.user;
            console.log('✅ Redirect sign-in successful!');
            console.log('   User:', user.email);
            
            const userData = {
              uid: user.uid,
              email: user.email || '',
              name: user.displayName || 'Usuario Google',
              photoUrl: user.photoURL || ''
            };
            
            resolve(userData);
          } else {
            console.log('ℹ️ No redirect result (user has not signed in yet)');
            resolve(null);
          }
        })
        .catch(error => {
          console.error('❌ Redirect result error:', error);
          reject(error);
        });
    });
  },
  
  /**
   * Check if Google Auth is available
   */
  isAvailable: function() {
    return typeof firebase !== 'undefined' && 
           typeof firebase.auth !== 'undefined';
  },
  
  /**
   * Get current signed-in user (if any)
   */
  getCurrentUser: function() {
    if (!this.isAvailable()) return null;
    
    const user = firebase.auth().currentUser;
    if (!user) return null;
    
    return {
      uid: user.uid,
      email: user.email || '',
      name: user.displayName || 'Usuario Google',
      photoUrl: user.photoURL || ''
    };
  }
};

console.log('✅ Google Auth Bridge loaded and ready');
