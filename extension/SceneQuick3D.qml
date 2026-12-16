// The violin drawn with Qt Quick 3D. Used when that module is available.
import QtQuick
import QtQuick3D
import QtQuick3D.Helpers
import "geometry.js" as G

Item {
    id: scene
    property var v: null            // the Violin item: camera, current note, options

    component Mesh3: Model {
        id: mm
        property var mesh: null
        readonly property var data3: mesh ? G.forQt(mesh) : null
        property alias rough: mat.roughness
        property alias coat: mat.clearcoatAmount
        property alias tint: mat.baseColor
        property alias glow: mat.emissiveFactor
        property alias metal: mat.metalness
        geometry: ProceduralMesh {
            positions: mm.data3 ? mm.data3.p : []
            normals: mm.data3 ? mm.data3.n : []
            colors: mm.data3 ? mm.data3.c : []
            indexes: mm.data3 ? mm.data3.i : []
        }
        materials: PrincipledMaterial {
            id: mat
            vertexColorsEnabled: true
            cullMode: Material.NoCulling
            roughness: 0.45
            clearcoatRoughnessAmount: 0.25
        }
    }

    View3D {
        id: view3d
        anchors.fill: parent
        camera: cam
        environment: SceneEnvironment {
            backgroundMode: SceneEnvironment.Transparent
            antialiasingMode: SceneEnvironment.MSAA
            antialiasingQuality: SceneEnvironment.High
        }

        Node {
            position: Qt.vector3d(scene.v.cx, scene.v.cy, 0)
            eulerRotation: Qt.vector3d(-scene.v.pitch, scene.v.yaw, 0)
            Node {
                eulerRotation.z: scene.v.roll
                PerspectiveCamera {
                    id: cam
                    z: scene.v.dist * scene.v.fit
                    fieldOfView: 36
                    clipNear: 20; clipFar: 5000
                }
                DirectionalLight { eulerRotation: Qt.vector3d(-38, -32, 0); brightness: 1.5; color: "#fff3e2" }
                DirectionalLight { eulerRotation: Qt.vector3d(25, 48, 0); brightness: 0.6; color: "#d5e4ff" }
                DirectionalLight { eulerRotation: Qt.vector3d(-5, 0, 0); brightness: 0.45 }
            }
        }

        Mesh3 { mesh: G.body(); rough: 0.42; coat: 0.5 }
        Mesh3 { mesh: G.bodyDark(); tint: "#170d09"; rough: 0.8 }
        Mesh3 { mesh: G.neck(); rough: 0.42; coat: 0.4 }
        Mesh3 { mesh: G.ebony(); rough: 0.36 }
        Mesh3 { mesh: G.bridge(); rough: 0.7 }

        Repeater3D {                // learning tapes
            model: G.TAPES
            Mesh3 {
                visible: scene.v.tapes
                mesh: G.tape(modelData.semis)
                tint: scene.v.fingerColors.length ? Qt.lighter(scene.v.fingerColors[modelData.finger], 1.25) : "white"
                rough: 0.75
            }
        }

        Repeater3D {                // strings: the one being played lights up
            model: 4
            Mesh3 {
                readonly property bool on: !!scene.v.cur && scene.v.cur.string === index
                mesh: G.string(index)
                tint: on ? "#ffe9a8" : "#b8a878"
                glow: on ? Qt.vector3d(0.75, 0.55, 0.15) : Qt.vector3d(0, 0, 0)
                rough: 0.3
            }
        }

        Repeater3D {                // places used by this score
            model: scene.v.places
            Model {
                visible: modelData.semis > 0
                source: "#Sphere"
                position: scene.v.spot(modelData)
                scale: Qt.vector3d(0.044, 0.044, 0.012)
                materials: PrincipledMaterial {
                    baseColor: scene.v.fingerColors[modelData.finger]
                    lighting: PrincipledMaterial.NoLighting
                    opacity: 0.6
                }
            }
        }
    }
}
