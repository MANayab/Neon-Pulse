import * as THREE from 'three';

const scene = new THREE.Scene();
scene.background = new THREE.Color(0x050510);

const camera = new THREE.PerspectiveCamera(75, window.innerWidth/window.innerHeight, 0.1, 1000);
camera.position.set(0, 2, 5);

const renderer = new THREE.WebGLRenderer({ canvas: document.getElementById('c'), antialias: true });
renderer.setSize(window.innerWidth, window.innerHeight);
renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));

const floorGeo = new THREE.PlaneGeometry(20, 20);
const floorMat = new THREE.MeshStandardMaterial({ color: 0x333333, roughness: 0.8 });
const floor = new THREE.Mesh(floorGeo, floorMat);
floor.rotation.x = -Math.PI / 2;
scene.add(floor);

const charGeo = new THREE.BoxGeometry(0.5, 1, 0.5);
const charMat = new THREE.MeshStandardMaterial({ color: 0x00ffcc, emissive: 0x003333 });
const character = new THREE.Mesh(charGeo, charMat);
character.position.y = 0.5;
scene.add(character);

const ambientLight = new THREE.AmbientLight(0x404040, 0.5);
scene.add(ambientLight);

const neonLight1 = new THREE.PointLight(0xff00ff, 2, 20);
neonLight1.position.set(5, 3, 0);
scene.add(neonLight1);

const neonLight2 = new THREE.PointLight(0x00ffff, 2, 20);
neonLight2.position.set(-5, 3, 0);
scene.add(neonLight2);

let time = 0;
function animate() {
    requestAnimationFrame(animate);
    time += 0.01;
    character.position.y = 0.5 + Math.sin(time * 5) * 0.1;
    character.rotation.y += 0.02;
    renderer.render(scene, camera);
}
animate();

window.addEventListener('resize', () => {
    camera.aspect = window.innerWidth / window.innerHeight;
    camera.updateProjectionMatrix();
    renderer.setSize(window.innerWidth, window.innerHeight);
});

console.log('Neon Pulse loaded!');
