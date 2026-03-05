import random
import os

def genera_test_particles(nome_file, num_particelle, max_posizione, max_energia, k, i):
    # Creiamo la cartella se non esiste
    os.makedirs(f'custom_test_files/test_{i+1}', exist_ok=True)
    percorso = os.path.join(f'custom_test_files/test_{i+1}', nome_file)
    
    with open(percorso, 'w') as f:
        # Prima riga: numero di particelle
        f.write(f"{num_particelle}\n")
        
        # Generiamo le coppie (posizione, energia)
        # Uso un set per le posizioni se vuoi che siano uniche, 
        # altrimenti togli il sorted e usa un range semplice
        posizioni = random.choices(range(max_posizione), k=num_particelle)
        for pos in posizioni:
            energia = random.randint(1, max_energia)
            f.write(f"{pos} {energia}\n")
            
    print(f"File '{percorso}' generato con {num_particelle} particelle.")


n_part = 2048  # Numero di particelle per il test
n_layer = 2048

for i in range(10):
    for j in range(10):
        for k in range(4):
            genera_test_particles(f"test_l{n_layer}_p{n_part}_v{k}", n_part, n_layer, 5000, k, (i*10)+j)
        n_part *= 2    
    n_layer *= 2
    n_part = 2048
    