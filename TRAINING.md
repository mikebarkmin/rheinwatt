# What the training plan does, and why

The plan is made from your settings and your logbook in `scripts/plan.gd`. This page lists its rules, what they rest on and how sure that is.
We read the abstracts of the studies, not every full text. The studies speak of groups; you are one person. This is general
advice and no medical one: with a heart condition, chest pain, or after years without training, see a doctor first.

| Rule | What it rests on | How sure |
|---|---|---|
| Most rides are easy, one or two a week are hard | Thirteen studies with 348 endurance athletes found no difference between much easy riding with some threshold work ("pyramidal") and with only very hard work ("polarized"). Recreational athletes may gain more VO2max from the first, competitive ones from the second. [Rosenblat 2025](https://doi.org/10.1007/s40279-024-02149-3). In twelve trained cyclists polarized did better than threshold training. [Neal 2013](https://doi.org/10.1152/japplphysiol.00652.2012) | well studied, small differences |
| 4 × 8 minutes just above the FTP is the main workout of the build phase | Two such sessions a week for seven weeks: +11.4 % (mean of three measures), against 5.5 % with 4 × 4 minutes, 5.6 % with 4 × 16 and 4.2 % with easy riding only. The riders went as hard as they could hold; 105 % of the FTP is our translation. [Seiler 2013](https://doi.org/10.1111/j.1600-0838.2011.01351.x) | one careful study, 35 recreational cyclists |
| 30 seconds hard, 15 easy in the peak phase | Three rounds of 13 improved the power over 20 minutes by 4.7 %, 4 × 5 minutes did not, in three weeks with three sessions each. [Rønnestad 2020](https://doi.org/10.1111/sms.13627) | 18 elite cyclists |
| First more minutes, then more watts. A workout you held (95 % of the target) comes back one step longer | Common practice | hardly tested by itself |
| Every fourth week has 60 % of the minutes, but keeps a hard ride | Habit of coaches. How twelve weeks are ordered made no difference to performance: block and traditional plans both brought 9 % over 5 and 40 minutes. [Almquist 2022](https://doi.org/10.3389/fphys.2022.837634) | habit more than proof |
| The minutes grow by 7 % a week, the longest ride by 10 % | Among 5,205 runners injuries became more frequent when one run was over 10 % longer than the longest of the last 30 days. [Schuster Brandt Frandsen 2025](https://doi.org/10.1136/bjsports-2024-109380). The 7 % are our own choice | large study, but about running |
| One or two weeks before the goal: 45 to 60 % of the minutes, as many days, still hard | Fourteen studies: up to 21 days, 41 to 60 % less, same intensity and frequency. [Wang 2023](https://doi.org/10.1371/journal.pone.0282838) | well studied |
| A missed hard ride is moved, an easy one is let go; "Keep my form" needs few hours | Two sessions a week, or a third to two thirds less time, keep endurance for up to 15 weeks if the intensity stays. [Spiering 2021](https://doi.org/10.1519/jsc.0000000000003964) | review for the general population, open for athletes |
| Two days between hard rides; after two empty weeks a fifth less, after three a new test | Endurance falls within weeks without training. [Barbieri 2023](https://doi.org/10.3389/fphys.2023.1334766). The numbers are our own choice | direction sure, numbers not |
| Tired or ill changes the day | In 56 studies what athletes said about themselves followed the training load better than objective measures. [Saw 2016](https://doi.org/10.1136/bjsports-2015-094758) | well studied |
| A bad night (Polar Nightly Recharge) makes a hard day easy, unless you feel fresh | Training by heart rate variability was not clearly better for performance, but fewer people gained nothing. [Düking 2021](https://doi.org/10.1016/j.jsams.2021.04.012) | small effect |
| Heavy strength training once or twice a week, if you want it | Seventeen studies with 262 cyclists: better performance and efficiency, same VO2max. [Llanos-Lagos 2026](https://doi.org/10.1007/s00421-025-05883-2) | low certainty |
| Longer threshold workouts ask for 97 %, not 100 % | 95 % of the best twenty minutes lay 12 ± 7 W above the highest steady power in 11 riders [Lillo-Beviá 2022](https://doi.org/10.1519/jsc.0000000000003403); that power was 93 % of it in 18 others [Inglis 2020](https://doi.org/10.1123/ijspp.2019-0214) | small studies that agree |

What we could not confirm: that 75 % of the best minute of a ramp test is the FTP. It is a widespread rule of thumb, so your watts may be
off by some percent. If threshold workouts feel far too hard or too easy, use the twenty-minute test or press + and − in the workout.

Low cadence with high force ("Strong legs") is in the climbing plan because riders like it; whether it does more than normal cadence is open.

## The steps of each workout

`Workout.LADDERS` in `scripts/workout.gd` holds them, from light to hard. The plan starts at the bottom, or on the second step with seven hours a week
or more. Easy weeks go one step down, the weeks before the goal two.
