# Zonas de la maqueta v6 de Badajoz (100 x 131): a qué barrio pertenece cada casilla. Lo usan los generadores de la v6.
def zona(x, y):
    if x <= 28:
        if x >= 22 and not (30 <= y <= 33 or 57 <= y <= 60 or 101 <= y <= 107): return 'rio'
        if y <= 27: return 'san_cristobal'
        if y <= 33: return 'cabeza_puente'
        if y <= 55: return 'vivero'
        if y <= 60: return 'ronda'
        if y <= 73: return 'universidad'
        if y <= 84: return 'estadio'
        if y <= 100: return 'parque_rio'
        if y <= 107: return 'bulevar'
        return 'dehesa'
    if y <= 7: return 'rio'
    if x >= 88:
        if y <= 55: return 'san_roque'
        if y <= 60: return 'ronda'
        return 'huertas'
    if x >= 84 and not (56 <= y <= 60 or 101 <= y <= 107): return 'avenida'
    if y <= 22: return 'alcazaba' if x <= 56 else 'trinidad'
    if y <= 55:
        if x >= 72: return 'castelar'
        if y <= 30 and x <= 52: return 'plaza_alta'
        return 'casco'
    if y <= 60: return 'ronda'
    if y <= 100:
        if x <= 41: return 'av_santa_marina'
        if y <= 80: return 'santa_marina'
        return 'alimana' if x <= 61 else 'legion'
    if y <= 107: return 'bulevar'
    return 'valdepasillas'
