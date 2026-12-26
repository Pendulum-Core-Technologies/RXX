# RXX
<img src="Images/banner.png" alt="bkg" width="1020">
RXX is a RetroStudio SaveInstance. Ever tired of using saveinstance( ) and getting games to look like hot garbage?

***Look no further, RXX is here!***

### Updates
+ We've switched to the Apache License.
+ Added **script loading**
  
  <img src="Images/scriptexample.png" alt="script saving" width="400">
+ Switched to a new format for ``game.raw`` which is way better than our previous JSON usage. [ JSON: 3.60mb | New: 2.99kb ]
+ Added better GUI compilation and loading

<img src="Images/minus.png" alt="minus" width="10"> We no longer (currently) support old games. Refer to the old RXX.

### The Script
```luau
loadstring(game:HttpGet("https://raw.githubusercontent.com/Pendulum-Core-Technologies/RXX/refs/heads/main/Scripts/Compiler.lua"))()
 -- That's the compiler ^^^
```
```luau
loadstring(game:HttpGet("https://raw.githubusercontent.com/Pendulum-Core-Technologies/RXX/refs/heads/main/Scripts/Loader.lua"))()
 -- That's the loader ^^^
```
