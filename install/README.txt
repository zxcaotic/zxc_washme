zxc Wash Me

1. Copy the folder zxc_washme into your resources. Keep its name.
2. Add this line to server.cfg:   ensure zxc_washme
   With ox_target or qb-target, put it below the target script.
3. Restart the server. Stand behind a dirty car and look at it with your target key, or type /washme

Players:  /washme          write on the car in front of you
          /washme wipe     wipe its window clean with the sleeve, with or without a writing
          /washme hide     hide all writings, only for yourself; once more shows them again

Admins:   /washmeadmin clear      remove the writing on the nearest car
          /washmeadmin clearall   remove every writing on the server (also from the server console)
          /washmeadmin who        who wrote on the nearest car
          /washmeadmin fit        move the dust by hand on a car of your own, if it floats or sinks into the glass
Who may do that is set in config.lua (Config.Admin.ace).

Dust settles on the whole rear window by itself when a car gets dirty, and goes when the car is washed. Config.Dirt.dust = false turns that off;
then there is only dust where somebody writes. Cars you added yourself get their own dust once you placed it with /washmeadmin fit.

A writing goes away when the car is washed. The script looks at the dirt of the car, so nothing has to be connected to your car wash.
If a wash script leaves the dirt as it is, call this on the server after the wash:   exports.zxc_washme:clear(netId)

There is no item, no SQL and nothing to install in your inventory.
