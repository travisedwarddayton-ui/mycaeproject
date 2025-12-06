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
   * Sign in with Google using Firebase popup
   * Returns a Promise that resolves with user data
   */
  signIn: function() {
    console.log('🌐 Google Auth Bridge: Starting sign-in...');
    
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
        
        console.log('🔍 Calling firebase.auth().signInWithPopup()...');
        
        // Trigger the popup
        firebase.auth().signInWithPopup(provider)
          .then(result => {
            const user = result.user;
            
            console.log('✅ Popup sign-in successful!');
            console.log('   User:', user.email);
            
            // Return user data
            const userData = {
              uid: user.uid,
              email: user.email || '',
              name: user.displayName || 'Usuario Google',
              photoUrl: user.photoURL || ''
            };
            
            resolve(userData);
          })
          .catch(error => {
            console.error('❌ Firebase popup error:', error);
            console.error('   Error code:', error.code);
            console.error('   Error message:', error.message);
            
            if (error.code === 'auth/popup-blocked') {
              reject(new Error('popup-blocked: El navegador bloqueó la ventana emergente. Por favor, permita ventanas emergentes para este sitio.'));
            } else if (error.code === 'auth/popup-closed-by-user') {
              reject(new Error('cancelled: Inicio de sesión cancelado por el usuario'));
            } else {
              reject(new Error(error.message || 'Error de autenticación'));
            }
          });
          
      } catch (error) {
        console.error('❌ Bridge error:', error);
        reject(error);
      }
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
