<?php
$jours = ['Dimanche', 'Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi'];
$mois = ['', 'janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];

$jourSemaine = $jours[(int) date('w')];
$jourMois = (int) date('j');
$moisNom = $mois[(int) date('n')];
$annee = date('Y');
$heure = date('H:i');

$dateFr = "$jourSemaine $jourMois $moisNom $annee";
?>
<!DOCTYPE html>
<html lang="fr">
<head>
<meta charset="UTF-8">
<title>Bonjour !</title>
<style>
  body {
    margin: 0;
    min-height: 100vh;
    display: flex;
    align-items: center;
    justify-content: center;
    font-family: 'Segoe UI', Verdana, sans-serif;
    background: linear-gradient(135deg, #ffecd2 0%, #fcb69f 50%, #ff9a9e 100%);
  }
  .carte {
    background: #fff;
    border-radius: 24px;
    padding: 3rem 4rem;
    text-align: center;
    box-shadow: 0 20px 40px rgba(0,0,0,0.15);
    max-width: 90vw;
  }
  .emoji {
    font-size: 4rem;
  }
  h1 {
    color: #ff6f61;
    font-size: 2rem;
    margin: 0.5rem 0;
  }
  .date {
    font-size: 1.5rem;
    color: #444;
    text-transform: capitalize;
    margin: 0.5rem 0;
  }
  .heure {
    font-size: 1rem;
    color: #999;
  }
</style>
</head>
<body>
  <div class="carte">
    <div class="emoji">👋☀️</div>
    <h1>Bonjour depuis Apache + PHP-FPM !</h1>
    <p class="date"><?php echo htmlspecialchars($dateFr); ?></p>
    <p class="heure">Il est <?php echo htmlspecialchars($heure); ?></p>
  </div>
</body>
</html>
