import Foundation

// Las pruebas de Soothe. Se corren con ./probar.sh desde la carpeta del proyecto.

setvbuf(stdout, nil, _IOLBF, 0)

pruebasPausa()
pruebasRespiracion()
pruebasConductor()
pruebasCatalogo()
pruebasVoces()
pruebasGrabaciones()
pruebasMezclador()
pruebasArchivos()
pruebasMedidas()
pruebasFiguras()
pruebasOnda()
pruebasMaceta()
pruebasVersiones()

print("\n\(total - fallos) de \(total) pruebas pasaron")
exit(fallos == 0 ? 0 : 1)
